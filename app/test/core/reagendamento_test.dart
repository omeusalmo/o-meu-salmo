import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:salmos_app/core/constants/app_constants.dart';
import 'package:salmos_app/core/notifications/agendador.dart';
import 'package:salmos_app/core/notifications/notification_service.dart';

import '../a11y/text_scale_harness.dart';

class _Notificacao extends NotificationService {
  final registro = <String>[];
  var falharNaProxima = false;

  @override
  Future<void> agendarJanela({
    required int hour,
    required int minute,
    required List<ItemAgenda> agenda,
  }) async {
    registro.add('começo $hour');
    if (falharNaProxima) {
      falharNaProxima = false;
      throw StateError('plugin');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    registro.add('fim $hour');
  }

  @override
  Future<void> cancelarJanela() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Notificacao notificacao;

  setUpAll(SalmosFixture.aquecer);

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppConstants.prefNotificationEnabled: true,
      AppConstants.prefNotificationHour: 7,
    });
    NotificationService.instance = notificacao = _Notificacao();
  });

  tearDown(() => NotificationService.instance = NotificationService());

  Future<void> reagendar() =>
      AgendadorSalmoDiario.reagendarDoCatalogo(SalmosFixture.repo);

  test('pedidos simultâneos entram em fila e o último vê o horário novo',
      () async {
    final primeiro = reagendar();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.prefNotificationHour, 21);
    final segundo = reagendar();
    await Future.wait([primeiro, segundo]);

    expect(notificacao.registro, ['começo 7', 'fim 7', 'começo 21', 'fim 21'],
        reason: 'dois agendamentos intercalados cancelam um ao outro');
  });

  test('falha de um não trava o próximo', () async {
    notificacao.falharNaProxima = true;
    await Future.wait([reagendar(), reagendar()]);

    expect(notificacao.registro, ['começo 7', 'começo 7', 'fim 7']);
  });

  testWidgets('voltar ao app reagenda', (t) async {
    final ouvinte =
        AgendadorSalmoDiario.ouvirRetomada(SalmosFixture.repo);
    addTearDown(ouvinte.dispose);
    for (final estado in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      t.binding.handleAppLifecycleStateChanged(estado);
    }
    expect(notificacao.registro, isEmpty);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(milliseconds: 100));

    expect(notificacao.registro, ['começo 7', 'fim 7']);
  });
}
