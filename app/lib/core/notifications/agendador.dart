import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/salmo.dart';
import '../../data/models/colecao.dart';
import '../../data/providers/onboarding_provider.dart';
import '../../data/repositories/salmos_repository.dart';
import '../../data/salmo_do_dia.dart';
import '../constants/copy_emocao.dart';
import '../constants/app_constants.dart';
import '../widget/widget_salmo.dart';
import 'notification_service.dart';

/// Monta a agenda de notificações a partir da mesma função que a Home usa.
///
/// É o único lugar que junta prefs, catálogo e calendário; o
/// [NotificationService] fica sem regra de negócio e testável sem plugin.
class AgendadorSalmoDiario {
  const AgendadorSalmoDiario._();

  /// Agendamento em curso. Os próximos esperam a vez: dois intercalados
  /// cancelariam avisos um do outro.
  static Future<void>? _fila;

  /// A abertura deste processo já pediu um agendamento.
  static bool _abriu = false;

  /// Retrato do último agendamento que deu certo.
  static const prefAssinatura = 'notif_assinatura';

  @visibleForTesting
  static void reiniciar() {
    _fila = null;
    _abriu = false;
  }

  static Future<void> _naFila(Future<void> Function() tarefa) {
    final anterior = _fila;
    late final Future<void> esta;
    esta = () async {
      // O erro do anterior é de quem o chamou; aqui só se espera a vez.
      await anterior?.catchError((_) {});
      await tarefa();
    }()
        .whenComplete(() {
      if (identical(_fila, esta)) _fila = null;
    });
    return _fila = esta;
  }

  /// Reagenda a janela inteira, sempre. Chamado na abertura (cobre reboot e
  /// update), no onboarding e quando o usuário muda algo em Ajustes.
  ///
  /// Sempre alimenta o widget. Da notificação, não agenda nada se estiver
  /// desligada, e cancela o que houver:
  /// assim desligar nas Configurações do Android não deixa alarme órfão.
  static Future<void> reagendar(
    List<Salmo> salmos, {
    required List<Colecao> colecoes,
  }) {
    _abriu = true;
    return _naFila(() => _reagendarAgora(salmos, colecoes));
  }

  /// Volta ao app e toque no aviso: reagenda só se mudou o dia, o horário, o
  /// sentimento, o liga/desliga ou a permissão. Puxar a cortina não mexe em
  /// nada. Antes da abertura não faz nada, porque a splash já vai agendar.
  /// Nunca propaga erro.
  static Future<void> reagendarSeMudou(SalmosRepository repo) async {
    if (!_abriu) return;
    try {
      await _naFila(() async {
        final prefs = await SharedPreferences.getInstance();
        if (await _assinatura(prefs) == prefs.getString(prefAssinatura)) return;
        await _reagendarAgora(
            await repo.getSalmos(), await repo.getColecoes());
      });
    } catch (e) {
      debugPrint('[Notif] reagendamento falhou: $e');
    }
  }

  /// `horário|sentimento|dia|ligado|permitido`. Os dois primeiros campos são os
  /// que invalidam um aviso atrasado (ver [NotificationService.agendarJanela]).
  static Future<String> _assinatura(SharedPreferences prefs) async {
    final hora = prefs.getInt(AppConstants.prefNotificationHour) ??
        AppConstants.defaultNotifHour;
    final minuto = prefs.getInt(AppConstants.prefNotificationMinute) ??
        AppConstants.defaultNotifMinute;
    return [
      '$hora:$minuto',
      emocaoSalva(prefs).name,
      diaCivil(DateTime.now()),
      prefs.getBool(AppConstants.prefNotificationEnabled) ?? false,
      await NotificationService.instance.avisosLiberados(),
    ].join('|');
  }

  static Future<void> _reagendarAgora(
    List<Salmo> salmos,
    List<Colecao> colecoes,
  ) async {
    if (salmos.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final assinatura = await _assinatura(prefs);
    final anterior = prefs.getString(prefAssinatura);
    // Falhou no meio: sem assinatura, a próxima volta tenta de novo.
    await prefs.remove(prefAssinatura);
    final agenda = await montarAgenda(
      salmos: salmos,
      prefs: prefs,
      colecoes: colecoes,
    );
    // Widget recebe a agenda antes do gate: ele independe da notificação.
    await WidgetSalmo.publicar(agenda, prefs);

    final ligada = prefs.getBool(AppConstants.prefNotificationEnabled) ?? false;
    if (!ligada) {
      await NotificationService.instance.cancelarJanela();
      await prefs.setString(prefAssinatura, assinatura);
      return;
    }

    final hora = prefs.getInt(AppConstants.prefNotificationHour) ??
        AppConstants.defaultNotifHour;
    final minuto = prefs.getInt(AppConstants.prefNotificationMinute) ??
        AppConstants.defaultNotifMinute;

    await NotificationService.instance.agendarJanela(
      hour: hora,
      minute: minuto,
      agenda: agenda,
      manterAtrasado: anterior != null &&
          assinatura.startsWith('${anterior.split('|').take(2).join('|')}|'),
    );
    await prefs.setString(prefAssinatura, assinatura);
  }

  /// Sem isto, quem mantém o app na memória por dias fica com a janela e o
  /// widget parados na última abertura a frio.
  static AppLifecycleListener ouvirRetomada(SalmosRepository repo) =>
      AppLifecycleListener(onResume: () => reagendarSeMudou(repo));

  /// A agenda dos próximos [NotificationService.horizonteDias] dias.
  ///
  /// Separado de [reagendar] para o teste conferir o conteúdo sem tocar no
  /// plugin nativo.
  static Future<List<ItemAgenda>> montarAgenda({
    required List<Salmo> salmos,
    required SharedPreferences prefs,
    List<Colecao> colecoes = const [],
  }) async {
    // Lê e persiste, igual à Home. Gerar uma semente efêmera aqui fazia a
    // notificação divergir do app até a Home montar pela primeira vez.
    final id = await identidadeDoUsuario(prefs);
    final hoje = diaCivil(DateTime.now());
    // Mesma emoção e mesmo filtro da Home (salmoDoDialProvider).
    final emocao = emocaoSalva(prefs);
    final filtrados = salmosDaColecao(salmos, colecoes, emocao.colecaoId);
    final frase = CopyEmocao.fraseAviso[emocao];

    return List.generate(NotificationService.horizonteDias, (i) {
      final r = salmoDoDiaComEmocao(
        todos: salmos,
        filtrados: filtrados,
        semente: id.semente,
        installDay: id.installDay,
        dia: hoje + i,
      );
      final salmo = r.salmo;
      return ItemAgenda(
        diaOffset: i,
        numero: salmo.numero,
        titulo: salmo.titulo,
        versiculo: _resumo(salmo.versiculos.first),
        // Só em dia de coleção; dia geral usa o aviso clássico.
        frase: r.daColecao ? frase : null,
      );
    });
  }

  /// Primeiro versículo, cortado em fronteira de palavra.
  ///
  /// A mediana é de 82 caracteres e só 6 dos 150 passam de 140, então o corte
  /// quase nunca acontece; quando acontece, o texto inteiro continua visível
  /// na notificação expandida (BigTextStyleInformation).
  static String _resumo(String versiculo, {int maximo = 120}) {
    final t = versiculo.trim();
    if (t.length <= maximo) return t;
    final corte = t.substring(0, maximo);
    final espaco = corte.lastIndexOf(' ');
    return '${corte.substring(0, espaco > 0 ? espaco : maximo).trimRight()}…';
  }
}
