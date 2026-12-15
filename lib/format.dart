import 'package:intl/intl.dart';

final _time = DateFormat('HH:mm', 'es');
final _dayTime = DateFormat("d MMM · HH:mm", 'es');
final _shortDayTime = DateFormat('d MMM HH:mm', 'es');
final _day = DateFormat("EEEE d 'de' MMMM", 'es');

String timeOf(DateTime t) => _time.format(t);

String dayLabel(DateTime t) {
  final s = _day.format(t);
  return s[0].toUpperCase() + s.substring(1);
}

/// "Hoy 10:42", "Ayer 18:05" o "3 dic · 09:10".
String whenLabel(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  if (day == today) return 'Hoy ${_time.format(t)}';
  if (day == today.subtract(const Duration(days: 1))) return 'Ayer ${_time.format(t)}';
  return _dayTime.format(t);
}

/// "11 dic 06:20": hora de otro día dentro de un período.
String dayTimeOf(DateTime t) => _shortDayTime.format(t);

String ago(DateTime? t) {
  if (t == null) return 'sin datos';
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'hace ${d.inSeconds.clamp(1, 59)} s';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  return whenLabel(t);
}

/// "3 h 05", "45 min".
String durationLabel(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  return '${d.inHours} h $m';
}

String kmLabel(double meters) {
  final km = meters / 1000;
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}

String speedLabel(double kmh) => '${kmh.round()} km/h';

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Buenos días';
  if (h < 19) return 'Buenas tardes';
  return 'Buenas noches';
}
