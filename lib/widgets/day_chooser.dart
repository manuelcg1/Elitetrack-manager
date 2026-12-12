import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:elite_track/theme/brand.dart';

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Chips "Hoy", "Ayer" y "Elegir fecha" del prototipo.
class DayChooser extends StatelessWidget {
  final DateTime day;
  final ValueChanged<DateTime> onChanged;

  const DayChooser({super.key, required this.day, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final custom = !sameDay(day, today) && !sameDay(day, yesterday);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        BrandChoice(label: 'Hoy', selected: sameDay(day, today), onTap: () => onChanged(today)),
        const SizedBox(width: 8),
        BrandChoice(
            label: 'Ayer', selected: sameDay(day, yesterday), onTap: () => onChanged(yesterday)),
        const SizedBox(width: 8),
        BrandChoice(
          label: custom ? DateFormat('d MMM', 'es').format(day) : 'Elegir fecha',
          icon: BrandIcons.calendar,
          selected: custom,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: day,
              firstDate: today.subtract(const Duration(days: 365)),
              lastDate: today,
              helpText: 'Elige el día',
            );
            if (picked != null) onChanged(picked);
          },
        ),
      ]),
    );
  }
}
