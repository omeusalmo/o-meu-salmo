import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';
import 'package:salmos_app/data/salmo_do_dia.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Android de mentira no nível do canal do plugin: cancelar apaga o alarme
/// pendente E o aviso da bandeja, como no aparelho.
class _Android {
  final pendentes = <int, String>{}; // id -> payload
  final datas = <int, String>{}; // id -> data agendada (yyyy-MM-dd)
  final bandeja = <int, String>{};
  var permitido = true;
  var importanciaDoCanal = 3;

  void disparar(int id) {
    bandeja[id] = pendentes.remove(id)!;
    datas.remove(id);
  }

  int idDaData(String data) =>
      datas.entries.singleWhere((e) => e.value == data).key;

  Future<Object?> responder(MethodCall c) async {
    switch (c.method) {
      case 'zonedSchedule':
        final a = c.arguments as Map;
        pendentes[a['id'] as int] = a['payload'] as String;
        datas[a['id'] as int] =
            (a['scheduledDateTime'] as String).substring(0, 10);
      case 'cancel':
        final id = (c.arguments as Map)['id'] as int;
        pendentes.remove(id);
        datas.remove(id);
        bandeja.remove(id);
      case 'cancelAll':
        pendentes.clear();
        datas.clear();
        bandeja.clear();
      case 'pendingNotificationRequests':
        return [
          for (final e in pendentes.entries)
            {'id': e.key, 'title': 't', 'body': 'b', 'payload': e.value},
        ];
      case 'areNotificationsEnabled':
        return permitido;
      case 'getNotificationChannels':
        return [
          {
            'id': 'salmo_diario',
            'name': 'Salmo do dia',
            'description': '',
            'groupId': null,
            'showBadge': true,
            'importance': importanciaDoCanal,
            'playSound': true,
            'enableLights': false,
            'enableVibration': true,
            'vibrationPattern': null,
            'ledColor': 0,
            'audioAttributesUsage': 5,
          },
        ];
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));

  late _Android android;
  late NotificationService servico;

  // Bem no futuro: o plugin recusa agendar no passado do relógio real.
  final base = DateTime.now().add(const Duration(days: 40));

  tz.TZDateTime momento(int dia, int hora, [int minuto = 0]) => tz.TZDateTime(
      tz.local, base.year, base.month, base.day + dia, hora, minuto);

  String data(int dia) => momento(dia, 12).toIso8601String().substring(0, 10);

  /// A agenda a partir do dia [dia]: o salmo de cada data é sempre o mesmo.
  List<ItemAgenda> agenda(int dia) => List.generate(
        NotificationService.horizonteDias,
        (i) => ItemAgenda(
            diaOffset: i,
            numero: 100 + dia + i,
            titulo: 't',
            versiculo: 'v'),
      );

  Future<void> agendar(
    int dia,
    int hora, {
    int aviso = 7,
    bool manterAtrasado = true,
  }) {
    servico.relogio = () => momento(dia, hora);
    return servico.agendarJanela(
      hour: aviso,
      minute: 0,
      agenda: agenda(dia),
      manterAtrasado: manterAtrasado,
    );
  }

  setUp(() {
    android = _Android();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      android.responder,
    );
    servico = NotificationService();
  });

  test('aviso já na bandeja sobrevive ao reagendamento', () async {
    await agendar(0, 6);
    final hoje = android.idDaData(data(0));
    android.disparar(hoje);

    await agendar(0, 9);

    expect(android.bandeja.keys, [hoje]);
    expect(android.pendentes.containsKey(hoje), isFalse,
        reason: 'o horário de hoje já passou: não há o que reagendar');
    expect(android.pendentes, hasLength(13));
  });

  test('horário passou e o alarme ainda não tocou: o de hoje não se perde',
      () async {
    await agendar(0, 6);
    final hoje = android.idDaData(data(0));

    await agendar(0, 7);

    expect(android.pendentes[hoje], '/salmos/100');
  });

  test('horário ou sentimento trocado: o atrasado antigo sai da fila',
      () async {
    await agendar(0, 6, aviso: 21);
    final hoje = android.idDaData(data(0));

    await agendar(0, 9, aviso: 8, manterAtrasado: false);

    expect(android.pendentes.containsKey(hoje), isFalse);
  });

  test('virada do dia: cada data guarda o seu id, nada some nem duplica',
      () async {
    await agendar(0, 6);
    final ontem = android.idDaData(data(0));
    final amanha = android.idDaData(data(1));
    android.disparar(ontem);

    await agendar(1, 6);

    expect(android.bandeja.keys, [ontem], reason: 'o exibido de ontem fica');
    expect(android.idDaData(data(1)), amanha);
    expect(android.pendentes[amanha], '/salmos/101');
    expect(android.datas.values.toSet(), hasLength(android.datas.length),
        reason: 'um alarme por data');
    expect(android.pendentes, hasLength(14));
  });

  test('virada do dia com o de ontem ainda por tocar: não é cancelado',
      () async {
    await agendar(0, 6, aviso: 23);
    final ontem = android.idDaData(data(0));

    await agendar(1, 0, aviso: 23);

    expect(android.pendentes[ontem], '/salmos/100');
    expect(android.pendentes, hasLength(15));
  });

  test('pendente mais velho que ontem é limpo', () async {
    await agendar(0, 6);
    final velhos = [android.idDaData(data(0)), android.idDaData(data(1))];

    await agendar(3, 6);

    expect(android.pendentes.keys.where(velhos.contains), isEmpty);
    expect(android.pendentes, hasLength(15), reason: '14 novos e o de ontem');
  });

  test('quem atualiza: ids antigos saem da fila, a bandeja fica', () async {
    android.pendentes.addAll({1: '/salmos/9', 1001: '/salmos/8'});
    android.bandeja[1000] = '/salmos/7';

    await agendar(0, 6);

    expect(android.pendentes.keys, isNot(anyOf(contains(1), contains(1001))));
    expect(android.bandeja.keys, [1000]);
    expect(android.pendentes, hasLength(14));
  });

  test('desligar apaga tudo', () async {
    await agendar(0, 6);
    android.disparar(android.idDaData(data(0)));

    await servico.cancelarJanela();

    expect(android.pendentes, isEmpty);
    expect(android.bandeja, isEmpty);
  });

  test('avisos liberados só com permissão e canal ligados', () async {
    expect(await servico.avisosLiberados(), isTrue);
    android.importanciaDoCanal = 0;
    expect(await servico.avisosLiberados(), isFalse);
    android.importanciaDoCanal = 3;
    android.permitido = false;
    expect(await servico.avisosLiberados(), isFalse);
  });

  test('o id do dia não esbarra nos antigos', () {
    final hoje = diaCivil(DateTime.now());
    for (var i = 0; i < 64; i++) {
      expect(NotificationService.idDoDia(hoje + i), greaterThanOrEqualTo(2000));
    }
  });
}
