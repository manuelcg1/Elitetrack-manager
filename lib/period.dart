import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/traccar_api.dart';

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime addDays(DateTime day, int n) => DateTime(day.year, day.month, day.day + n);

/// Días de calendario entre dos fechas (sin depender de la hora).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

enum PeriodKind { today, yesterday, custom }

/// Período continuo de un reporte. [from] y [to] van al minuto y ambos se incluyen.
class Period {
  final DateTime from;
  final DateTime to;
  final PeriodKind kind;
  const Period(this.from, this.to, [this.kind = PeriodKind.custom]);

  factory Period.day(DateTime day, [PeriodKind kind = PeriodKind.custom]) =>
      Period(dayOf(day), DateTime(day.year, day.month, day.day, 23, 59), kind);
  factory Period.today() => Period.day(DateTime.now(), PeriodKind.today);
  factory Period.yesterday() => Period.day(addDays(DateTime.now(), -1), PeriodKind.yesterday);

  int get days => daysBetween(from, to) + 1;
  bool get _fullDays => from.hour == 0 && from.minute == 0 && to.hour == 23 && to.minute == 59;

  /// "9 dic", "9 – 13 dic" o "28 nov – 3 dic".
  String get shortLabel {
    final end = DateFormat('d MMM', 'es').format(to);
    if (days == 1) return end;
    final sameMonth = from.month == to.month && from.year == to.year;
    return '${DateFormat(sameMonth ? 'd' : 'd MMM', 'es').format(from)} – $end';
  }

  /// "Jue 10 dic · de 09:00 a 12:00" o "Del mié 9 dic, 08:00 al dom 13 dic, 18:30".
  String get longLabel {
    final day = DateFormat('EEE d MMM', 'es'), hour = DateFormat('HH:mm');
    if (days == 1) {
      final d = day.format(from);
      return '${d[0].toUpperCase()}${d.substring(1)} · '
          '${_fullDays ? 'todo el día' : 'de ${hour.format(from)} a ${hour.format(to)}'}';
    }
    return 'Del ${day.format(from)}, ${hour.format(from)} al ${day.format(to)}, ${hour.format(to)}';
  }

  /// Para el nombre del archivo.
  String get fileLabel {
    final f = DateFormat('yyyy-MM-dd');
    return days == 1 ? f.format(from) : '${f.format(from)} a ${f.format(to)}';
  }

  /// Un tramo por día: el servidor calcula las paradas con todas las posiciones
  /// solo hasta 24 horas; con más usa un cálculo rápido que omite algunas.
  List<(DateTime, DateTime)> chunks([DateTime? now]) {
    var end = to.add(const Duration(minutes: 1));
    final limit = now ?? DateTime.now();
    if (end.isAfter(limit)) end = limit;
    final result = <(DateTime, DateTime)>[];
    var start = from;
    while (start.isBefore(end)) {
      final next = addDays(start, 1);
      final stop = next.isBefore(end) ? next : end;
      result.add((start, stop));
      start = stop;
    }
    return result;
  }
}

/// Posiciones del período, pedidas día por día. [active] permite abandonar la
/// carga si el usuario cambió de período o salió.
Future<List<Position>> loadRoute(int deviceId, Period period, bool Function() active) async {
  final result = <Position>[];
  for (final (from, to) in period.chunks()) {
    if (!active()) break;
    final part = await TraccarApi.instance.route(deviceId, from, to);
    // El punto justo a medianoche viene en los dos días.
    final seen = result.isEmpty ? null : result.last.id;
    result.addAll(part.where((p) => p.valid && (p.id == 0 || p.id != seen)));
  }
  return result;
}

/// Paradas del período; sin el menú de reportes se calculan con las posiciones.
Future<List<Stop>> loadStops(int deviceId, Period period, bool Function() active) async {
  final api = TraccarApi.instance;
  var reports = Fleet.instance.canReports;
  final parts = <List<Stop>>[];
  for (final (from, to) in period.chunks()) {
    if (!active()) break;
    if (reports) {
      try {
        parts.add(await api.stops(deviceId, from, to));
        continue;
      } on ApiException catch (e) {
        if (!e.forbidden) rethrow;
        reports = false;
      }
    }
    parts.add(computeStops(await api.route(deviceId, from, to)));
  }
  return joinStops(parts);
}

/// Une los días: una parada que cruza la medianoche llega partida en dos.
List<Stop> joinStops(List<List<Stop>> parts) {
  const distance = Distance();
  final result = <Stop>[];
  for (final part in parts) {
    final sorted = [...part]..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i < sorted.length; i++) {
      final s = sorted[i];
      if (i == 0 && result.isNotEmpty) {
        final last = result.last;
        final near = distance(LatLng(last.latitude, last.longitude), LatLng(s.latitude, s.longitude));
        if (s.start.difference(last.end) <= const Duration(minutes: 90) && near <= 200) {
          result.last = Stop(last.start, s.end, last.latitude, last.longitude, last.address ?? s.address);
          continue;
        }
      }
      result.add(s);
    }
  }
  return result;
}

/// Paradas agrupadas por el día en que empezaron, del más reciente al más antiguo.
List<(DateTime, List<Stop>)> stopsByDay(List<Stop> stops) {
  final groups = <DateTime, List<Stop>>{};
  for (final s in stops) {
    groups.putIfAbsent(dayOf(s.start), () => []).add(s);
  }
  final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final d in days) (d, groups[d]!)];
}
