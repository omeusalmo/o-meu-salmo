import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../data/salmo_do_dia.dart';

/// Um dia da janela de notificações, com tudo já resolvido.
class ItemAgenda {
  const ItemAgenda({
    required this.diaOffset,
    required this.numero,
    required this.titulo,
    required this.versiculo,
    this.frase,
  });

  /// 0 = hoje, 1 = amanhã, e assim por diante.
  final int diaOffset;
  final int numero;
  final String titulo;

  /// Primeiro versículo do salmo, o mesmo que a Home mostra em destaque.
  final String versiculo;

  /// Frase por emoção para o título do aviso (nunca nomeia a emoção, aparece
  /// na tela bloqueada). Null = título clássico 'Salmo N · titulo'.
  final String? frase;
}

class NotificationService {
  /// Público só para o teste conseguir criar um dublê por herança.
  NotificationService();
  /// Trocável em teste (a permissão de notificação depende de plataforma
  /// nativa, que não existe sob flutter test). Em produção nunca é
  /// reatribuído.
  static NotificationService instance = NotificationService();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Ligado pelo main.dart. O serviço não conhece o go_router: só avisa a
  /// rota que o payload pediu.
  void Function(String rota)? onSelecionarRota;

  /// Toque guardado quando o app foi aberto pela notificação estando morto.
  /// A splash consome no fim da inicialização (ver consumirRotaPendente).
  ({String rota, int? id})? _pendente;

  /// Chamado quando uma rota de notificação é de fato consumida, em qualquer
  /// um dos dois caminhos, com o id do aviso tocado (ver [idEhDoDia]). Ligado
  /// no main.
  void Function(String rota, int? id)? aoAbrirPorNotificacao;

  /// Devolve a rota pendente uma única vez.
  String? consumirRotaPendente() {
    final p = _pendente;
    _pendente = null;
    if (p != null) aoAbrirPorNotificacao?.call(p.rota, p.id);
    return p?.rota;
  }

  /// Id da notificação única e repetente da 1.0.2. Não some no update: se
  /// não for cancelado explicitamente, quem atualizou continua recebendo o
  /// mesmo salmo todo dia para sempre.
  static const int _idLegado = 1;

  /// Um id por dia civil: a mesma data tem sempre o mesmo id, então a virada do
  /// dia não desloca nada e reagendar nunca cancela o aviso de outra data.
  /// Faixa própria: até a 1.0.8 os ids eram 1000 + índice na janela.
  static const int _idBase = 2000;

  /// Quantos dias agendar de uma vez.
  ///
  /// A janela é reagendada a cada abertura do app. Só reagendar na abertura
  /// falharia justamente para quem parou de abrir, que é quem a notificação
  /// existe para trazer de volta; e só agendar de uma vez acabaria em algum
  /// momento. Quatorze cobre duas semanas de ausência, fica muito abaixo do
  /// teto de alarmes do Android, e se a pessoa sumiu por mais que isso,
  /// parar de insistir é o comportamento certo.
  static const int horizonteDias = 14;

  /// Período dos ids. Maior que [horizonteDias] com folga: dois dias só dividem
  /// um id a 64 dias de distância.
  static const int _tetoIds = 64;
  // ⚠️ _channelId é chave técnica do canal no Android, NÃO renomear: trocar
  // cria um canal duplicado e quem já configurou perde o ajuste.
  static const String _channelId   = 'salmo_diario';
  // Nome visível nas Configurações do Android. A renomeação é aplicada por
  // createNotificationChannel em init(), que atualiza o canal existente.
  static const String _channelName = 'Salmo do dia';

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(_zonaDoAparelho());

    const androidInit = AndroidInitializationSettings('@mipmap/launcher_icon');
    const iosInit     = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (resposta) {
        final rota = resposta.payload;
        if (rota == null || rota.isEmpty) return;
        final abrir = onSelecionarRota;
        // App vivo: navega na hora. App ainda subindo: guarda para a splash.
        if (abrir != null) {
          aoAbrirPorNotificacao?.call(rota, resposta.id);
          abrir(rota);
        } else {
          _pendente = (rota: rota, id: resposta.id);
        }
      },
    );

    // Cria o canal explicitamente, e não pelo AndroidNotificationDetails.
    //
    // O plugin só cria o canal quando ele NÃO existe E a ação é
    // createIfNotExists (ver canCreateNotificationChannel no fonte). Com
    // channelAction.update, usado aqui para renomear o canal de quem vinha da
    // 1.0.1, instalação nova nunca ganhava canal, e sem canal o Android 8+
    // descarta a notificação sem erro nenhum: o alarme dispara, o receiver
    // roda, e nada aparece.
    //
    // createNotificationChannel é idempotente: cria se não existe e atualiza
    // nome e descrição se existe, que é exatamente o que os dois casos pedem.
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Um Salmo por dia, no horário que você escolher.',
        importance: Importance.defaultImportance,
      ),
    );

    // App aberto a partir da notificação com o processo morto: o toque não
    // passa pelo callback acima, vem daqui.
    final abertura = await _plugin.getNotificationAppLaunchDetails();
    if (abertura?.didNotificationLaunchApp ?? false) {
      final resposta = abertura?.notificationResponse;
      final rota = resposta?.payload;
      if (rota != null && rota.isNotEmpty) {
        _pendente = (rota: rota, id: resposta?.id);
      }
    }

    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(
            alert: true, badge: true, sound: true,
          ) ??
          false;
    }
    return false;
  }

  /// Trocável em teste, para simular horário passado e virada do dia.
  @visibleForTesting
  tz.TZDateTime Function() relogio = () => tz.TZDateTime.now(tz.local);

  /// Id do aviso de um dia civil (ver `diaCivil`).
  static int idDoDia(int dia) => _idBase + dia % _tetoIds;

  /// Se o aviso [id] é o do dia civil [dia]. Null quando o id não diz o dia
  /// (avisos agendados até a 1.0.8).
  static bool? idEhDoDia(int? id, int dia) =>
      id == null || id < _idBase ? null : id == idDoDia(dia);

  /// Se um aviso agendado vai mesmo aparecer: permissão do app e canal ligados.
  Future<bool> avisosLiberados() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (!(await android?.areNotificationsEnabled() ?? false)) return false;
      final canais = await android?.getNotificationChannels() ?? const [];
      return !canais.any(
          (c) => c.id == _channelId && c.importance == Importance.none);
    } catch (_) {
      return false;
    }
  }

  /// Agenda a janela de notificações do Salmo do dia.
  ///
  /// Não decide nada: recebe a agenda pronta (ver `agendador.dart`), para a
  /// escolha do salmo viver num lugar só, compartilhado com a Home. Cada item
  /// é agendado uma vez, sem `matchDateTimeComponents`, então cada dia mostra
  /// o seu próprio salmo em vez de repetir o mesmo para sempre.
  ///
  /// Só cancela o que está pendente: cancelar no plugin também apaga o aviso da
  /// bandeja. Com [manterAtrasado] (horário e sentimento iguais aos do último
  /// agendamento), os de hoje e de ontem cujo horário passou sem tocar ficam: o
  /// alarme é inexato e ainda vai chegar.
  Future<void> agendarJanela({
    required int hour,
    required int minute,
    required List<ItemAgenda> agenda,
    bool manterAtrasado = false,
  }) async {
    final agora = relogio();
    final hoje = diaCivil(agora);
    tz.TZDateTime horarioEm(int diaOffset) => tz.TZDateTime(
          tz.local, agora.year, agora.month, agora.day, hour, minute,
        ).add(Duration(days: diaOffset));

    final futuros = [
      for (final item in agenda.take(horizonteDias))
        if (horarioEm(item.diaOffset).isAfter(agora)) item,
    ];
    final ficam = {
      for (final item in futuros) idDoDia(hoje + item.diaOffset),
      if (manterAtrasado) ...[
        if (!horarioEm(0).isAfter(agora)) idDoDia(hoje),
        idDoDia(hoje - 1),
      ],
    };

    // O id da 1.0.2 vai sempre: sem isto a notificação congelada sobrevive ao
    // update e continua disparando ao lado da janela nova.
    await _plugin.cancel(_idLegado);
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (!ficam.contains(p.id)) await _plugin.cancel(p.id);
    }

    for (final item in futuros) {
      await _plugin.zonedSchedule(
        idDoDia(hoje + item.diaOffset),
        item.frase ?? 'Salmo ${item.numero} · ${item.titulo}',
        item.versiculo,
        horarioEm(item.diaOffset),
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            // O canal é criado e mantido em init(). Aqui fica a rede de
            // segurança, caso o init tenha falhado em algum OEM.
            channelAction: AndroidNotificationChannelAction.createIfNotExists,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            icon: '@mipmap/launcher_icon',
            // Sem agrupar, quem passa duas semanas sem abrir volta a um painel
            // com 14 avisos empilhados. Isso lê como spam e é gatilho de
            // desinstalação justamente em quem a janela queria recuperar.
            groupKey: _channelId,
            styleInformation: BigTextStyleInformation(
              item.versiculo,
              summaryText: item.frase != null
                  ? 'Salmo ${item.numero} · ${item.titulo}'
                  : 'Seu Salmo de hoje',
            ),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: '/salmos/${item.numero}',
      );
    }
  }

  /// Aviso desligado: apaga pendentes e bandeja, de qualquer versão. O app não
  /// tem outro tipo de notificação.
  Future<void> cancelarJanela() => _plugin.cancelAll();

  /// Descobre o fuso do aparelho sem depender de pacote nativo.
  ///
  /// `tz.initializeTimeZones()` deixa `tz.local` em UTC (src/env.dart faz
  /// `_local = _UTC`). Sem resolver isso, quem escolhe 08:00 recebe a
  /// notificação às 05:00 de Brasília.
  ///
  /// A busca casa o deslocamento de agora E o de daqui a seis meses. Os dois
  /// juntos separam fuso com horário de verão de fuso sem: só o deslocamento
  /// atual acharia dezenas de zonas equivalentes e poderia escolher uma que
  /// muda de hora em época diferente.
  ///
  /// Reserva é São Paulo, e não UTC: o app só é distribuído no Brasil, então
  /// errar para o fuso do público é melhor que errar três horas para todos.
  static tz.Location _zonaDoAparelho() {
    final agora = DateTime.now();
    final emSeisMeses = agora.add(const Duration(days: 182));
    final deslocamentoAgora = agora.timeZoneOffset;
    final deslocamentoDepois = emSeisMeses.timeZoneOffset;

    for (final local in tz.timeZoneDatabase.locations.values) {
      final a = Duration(
          milliseconds: local.timeZone(agora.millisecondsSinceEpoch).offset);
      final b = Duration(
          milliseconds:
              local.timeZone(emSeisMeses.millisecondsSinceEpoch).offset);
      if (a == deslocamentoAgora && b == deslocamentoDepois) return local;
    }
    return tz.getLocation('America/Sao_Paulo');
  }

}
