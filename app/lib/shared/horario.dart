import 'package:flutter/material.dart';

/// Horário do Salmo do dia, no formato que o app mostra: 07:00.
String formatarHora(int hora, int minuto) =>
    '${hora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';

/// O seletor de horário de Ajustes e do onboarding.
Future<TimeOfDay?> escolherHorario(
  BuildContext context,
  int hora,
  int minuto,
) =>
    showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hora, minute: minuto),
      helpText: 'Horário do Salmo do dia',
      cancelText: 'Cancelar',
    );
