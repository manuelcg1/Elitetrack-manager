import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:elite_track/period.dart';
import 'package:elite_track/theme/brand.dart';

/// Opciones "Hoy", "Ayer" y "Elegir fechas y horas", con el período elegido debajo.
class PeriodChooser extends StatelessWidget {
  final Period period;
  final int maxDays;
  final ValueChanged<Period> onChanged;

  const PeriodChooser(
      {super.key, required this.period, required this.maxDays, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final custom = period.kind == PeriodKind.custom;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          BrandChoice(
              label: 'Hoy',
              selected: period.kind == PeriodKind.today,
              onTap: () => onChanged(Period.today())),
          const SizedBox(width: 8),
          BrandChoice(
              label: 'Ayer',
              selected: period.kind == PeriodKind.yesterday,
              onTap: () => onChanged(Period.yesterday())),
          const SizedBox(width: 8),
          BrandChoice(
            label: custom ? period.shortLabel : 'Elegir fechas y horas',
            icon: BrandIcons.calendar,
            selected: custom,
            onTap: () async {
              final picked = await showPeriodSheet(context, period, maxDays);
              if (picked != null) onChanged(picked);
            },
          ),
        ]),
      ),
      if (custom) ...[
        const SizedBox(height: 8),
        Text(period.longLabel, style: const TextStyle(fontSize: 13, color: Brand.muted)),
      ],
    ]);
  }
}

Future<Period?> showPeriodSheet(BuildContext context, Period period, int maxDays) =>
    showModalBottomSheet<Period>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PeriodSheet(period: period, maxDays: maxDays),
    );

class _PeriodSheet extends StatefulWidget {
  final Period period;
  final int maxDays;
  const _PeriodSheet({required this.period, required this.maxDays});

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  final _today = dayOf(DateTime.now());
  late final _first = addDays(_today, -365);
  late DateTime _a = dayOf(widget.period.from);
  late DateTime? _b = dayOf(widget.period.to);
  late TimeOfDay _from = TimeOfDay.fromDateTime(widget.period.from);
  late TimeOfDay _to = TimeOfDay.fromDateTime(widget.period.to);
  late DateTime _month = DateTime(widget.period.to.year, widget.period.to.month);

  static DateTime _at(DateTime d, TimeOfDay t) => DateTime(d.year, d.month, d.day, t.hour, t.minute);

  void _pick(DateTime d) => setState(() {
        if (_b != null) {
          _a = d;
          _b = null;
        } else if (d.isBefore(_a)) {
          _a = d;
        } else {
          _b = d;
        }
      });

  bool _enabled(DateTime d) =>
      !d.isAfter(_today) &&
      !d.isBefore(_first) &&
      (_b != null || daysBetween(_a, d) < widget.maxDays);

  /// Motivo por el que el período elegido no sirve, si lo hay.
  String? get _problem {
    final b = _b;
    if (b == null) return null;
    if (!_at(b, _to).isAfter(_at(_a, _from))) {
      return 'La hora final debe ser posterior a la hora inicial.';
    }
    if (!_at(_a, _from).isBefore(DateTime.now())) return 'La hora inicial todavía no llega.';
    return null;
  }

  Future<void> _pickTime(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _from : _to,
      helpText: start ? 'Hora inicial' : 'Hora final',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => start ? _from = picked : _to = picked);
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    final problem = _problem;
    final days = b == null ? 0 : daysBetween(_a, b) + 1;
    final text = DateFormat('EEE d MMM', 'es');
    final month = DateFormat('MMMM yyyy', 'es').format(_month);
    final lastMonth = !_month.isBefore(DateTime(_today.year, _today.month));
    final firstMonth = !_month.isAfter(DateTime(_first.year, _first.month));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetTitle('Elige fechas y horas'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _side('Desde', text.format(_a), 'Hora inicial', _from, false, () => _pickTime(true))),
          const SizedBox(width: 10),
          Expanded(
              child: _side('Hasta', b == null ? 'Elige el día' : text.format(b), 'Hora final', _to,
                  b == null, () => _pickTime(false))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          IconButton(
            tooltip: 'Mes anterior',
            onPressed: firstMonth
                ? null
                : () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
            icon: BrandIcon(BrandIcons.chevronLeft,
                size: 20, color: firstMonth ? Brand.border : Brand.navy),
          ),
          Expanded(
            child: Text('${month[0].toUpperCase()}${month.substring(1)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          IconButton(
            tooltip: 'Mes siguiente',
            onPressed: lastMonth
                ? null
                : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
            icon: BrandIcon(BrandIcons.chevronRight,
                size: 20, color: lastMonth ? Brand.border : Brand.navy),
          ),
        ]),
        Row(children: [
          for (final l in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
            Expanded(
              child: Text(l,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Brand.muted)),
            ),
        ]),
        const SizedBox(height: 4),
        ..._weeks(),
        const SizedBox(height: 10),
        Text(
          problem ??
              (b == null
                  ? 'Ahora toca el último día. Para ver un solo día, toca el mismo otra vez.'
                  : 'Hasta ${widget.maxDays} días. Toca otro día para empezar de nuevo.'),
          style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: problem == null ? Brand.muted : Brand.redText,
              fontWeight: problem == null ? FontWeight.w400 : FontWeight.w600),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: b == null || problem != null
                ? null
                : () => Navigator.of(context).pop(Period(_at(_a, _from), _at(b, _to))),
            child: Text(b == null
                ? 'Elige el último día'
                : days == 1
                    ? 'Ver 1 día'
                    : 'Ver $days días'),
          ),
        ),
      ]),
    );
  }

  Widget _side(String label, String day, String timeLabel, TimeOfDay time, bool waiting, VoidCallback onTime) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: waiting ? Colors.white : Brand.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: waiting ? Brand.greenMid : Brand.bg, width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Brand.muted)),
          Text(day, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(timeLabel, style: const TextStyle(fontSize: 12, color: Brand.muted)),
          const SizedBox(height: 4),
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Brand.border, width: 1.5)),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTime,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                child: Row(children: [
                  Expanded(
                    child: Text(
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  const BrandIcon(BrandIcons.clock, size: 18, color: Brand.muted),
                ]),
              ),
            ),
          ),
        ]),
      );

  List<Widget> _weeks() {
    final lead = _month.weekday - 1;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    return [
      for (var w = 0; w * 7 < lead + count; w++)
        Row(children: [
          for (var i = w * 7; i < w * 7 + 7; i++)
            Expanded(
              child: i < lead || i >= lead + count
                  ? const SizedBox(height: 44)
                  : _cell(DateTime(_month.year, _month.month, i - lead + 1)),
            ),
        ]),
    ];
  }

  Widget _cell(DateTime d) {
    final b = _b;
    final isA = d == _a, isB = d == b;
    final inRange = b != null && _a != b && !d.isBefore(_a) && !d.isAfter(b);
    final enabled = _enabled(d);
    final tint = Brand.greenTint, none = Brand.greenTint.withValues(alpha: 0);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: isA || isB,
      label: DateFormat("EEEE d 'de' MMMM", 'es').format(d),
      excludeSemantics: true,
      onTap: enabled ? () => _pick(d) : null,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: !inRange
            ? null
            : BoxDecoration(
                gradient: LinearGradient(
                    colors: [isA ? none : tint, isA ? none : tint, isB ? none : tint, isB ? none : tint],
                    stops: const [0, .5, .5, 1])),
        child: Material(
          color: isA || isB ? Brand.navy : Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? () => _pick(d) : null,
            child: SizedBox(
              width: 42,
              height: 42,
              child: Center(
                child: Text('${d.day}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: isA || isB ? FontWeight.w700 : FontWeight.w500,
                        color: isA || isB
                            ? Colors.white
                            : enabled
                                ? Brand.navy
                                : Brand.offline)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Título de una hoja inferior con su botón de cerrar.
class SheetTitle extends StatelessWidget {
  final String text;
  const SheetTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(text, style: Brand.title(20))),
        IconButton(
          tooltip: 'Cerrar',
          style: IconButton.styleFrom(backgroundColor: Brand.soft, fixedSize: const Size(44, 44)),
          onPressed: () => Navigator.of(context).pop(),
          icon: const BrandIcon(BrandIcons.close, size: 18),
        ),
      ]);
}
