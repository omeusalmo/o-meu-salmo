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
      // O app mostra 24 horas. Sem isto, em aparelho ajustado para 12 horas o
      // mostrador pt-BR é de 24 mas o campo digitado recusa horas acima de 12.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
