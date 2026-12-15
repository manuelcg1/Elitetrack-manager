import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/period.dart';
import 'package:elite_track/screens/vehicle_screen.dart';

/// Formato de una celda; el índice es su estilo en styles.xml.
enum CellKind {
  text(0),
  title(0),
  header(0),
  date(164),
  time(165),
  duration(166),
  decimal(167),
  integer(1),
  coordinate(168);

  final int format;
  const CellKind(this.format);
}

class SheetData {
  final String name;
  final String title;
  final List<String> notes;

  /// Encabezado, formato y ancho.
  final List<(String, CellKind, double)> columns;
  final List<List<Object?>> rows;
  const SheetData(this.name, this.title, this.notes, this.columns, this.rows);
}

/// Excel (.xlsx) hecho en el teléfono, sin depender de las plantillas del servidor.
Future<Uint8List> buildExcel(List<SheetData> sheets) => compute(encodeExcel, sheets);

Uint8List encodeExcel(List<SheetData> sheets) {
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006';
  const type = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final archive = Archive();
  void add(String name, String xml) => archive.addFile(ArchiveFile.bytes(name, utf8.encode('$head$xml')));
  String each(String Function(int i) xml) => [for (var i = 1; i <= sheets.length; i++) xml(i)].join();

  add(
      '[Content_Types].xml',
      '<Types xmlns="$pkg/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="$type.sheet.main+xml"/>'
          '<Override PartName="/xl/styles.xml" ContentType="$type.styles+xml"/>'
          '${each((i) => '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$type.worksheet+xml"/>')}'
          '</Types>');
  add(
      '_rels/.rels',
      '<Relationships xmlns="$pkg/relationships">'
          '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  add(
      'xl/workbook.xml',
      '<workbook xmlns="$main" xmlns:r="$rel"><sheets>'
          '${each((i) => '<sheet name="${_xml(sheets[i - 1].name)}" sheetId="$i" r:id="rId$i"/>')}'
          '</sheets></workbook>');
  add(
      'xl/_rels/workbook.xml.rels',
      '<Relationships xmlns="$pkg/relationships">'
          '${each((i) => '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>')}'
          '<Relationship Id="rId${sheets.length + 1}" Type="$rel/styles" Target="styles.xml"/></Relationships>');
  final styles = [
    for (final k in CellKind.values)
      '<xf numFmtId="${k.format}" fontId="${k == CellKind.title ? 1 : k == CellKind.header ? 2 : 0}" '
          'fillId="${k == CellKind.header ? 2 : 0}" borderId="0" xfId="0" '
          'applyNumberFormat="1" applyFont="1" applyFill="1"/>'
  ].join();
  add(
      'xl/styles.xml',
      '<styleSheet xmlns="$main"><numFmts count="5">'
          '<numFmt numFmtId="164" formatCode="dd/mm/yyyy"/><numFmt numFmtId="165" formatCode="hh:mm:ss"/>'
          '<numFmt numFmtId="166" formatCode="[h]:mm"/><numFmt numFmtId="167" formatCode="0.0"/>'
          '<numFmt numFmtId="168" formatCode="0.000000"/></numFmts>'
          '<fonts count="3"><font><sz val="11"/><name val="Calibri"/></font>'
          '<font><b/><sz val="14"/><name val="Calibri"/></font>'
          '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts>'
          '<fills count="3"><fill><patternFill patternType="none"/></fill>'
          '<fill><patternFill patternType="gray125"/></fill>'
          '<fill><patternFill patternType="solid"><fgColor rgb="FF0B1F33"/></patternFill></fill></fills>'
          '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
          '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
          '<cellXfs count="${CellKind.values.length}">$styles</cellXfs>'
          '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>');
  for (var i = 0; i < sheets.length; i++) {
    add('xl/worksheets/sheet${i + 1}.xml', _sheet(sheets[i], main));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String _sheet(SheetData s, String ns) {
  final headerRow = s.notes.length + 3;
  final out = StringBuffer('<worksheet xmlns="$ns"><sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="$headerRow" topLeftCell="A${headerRow + 1}" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews><cols>');
  for (var c = 0; c < s.columns.length; c++) {
    out.write('<col min="${c + 1}" max="${c + 1}" width="${s.columns[c].$3}" customWidth="1"/>');
  }
  out.write('</cols><sheetData>');
  var r = 1;
  void row(List<Object?> values, CellKind Function(int) kindOf) {
    out.write('<row r="$r">');
    for (var c = 0; c < values.length; c++) {
      final v = values[c];
      if (v == null) continue;
      final kind = kindOf(c);
      final cell = '<c r="${String.fromCharCode(65 + c)}$r" s="${kind.index}"';
      final number = switch (v) {
        num() => v,
        Duration() => v.inSeconds / 86400,
        DateTime() => kind == CellKind.date
            ? daysBetween(DateTime(1899, 12, 30), v)
            : (v.hour * 3600 + v.minute * 60 + v.second) / 86400,
        _ => null,
      };
      out.write(number != null
          ? '$cell><v>$number</v></c>'
          : '$cell t="inlineStr"><is><t xml:space="preserve">${_xml('$v')}</t></is></c>');
    }
    out.write('</row>');
    r++;
  }

  row([s.title], (_) => CellKind.title);
  for (final n in s.notes) {
    row([n], (_) => CellKind.text);
  }
  r++;
  row([for (final c in s.columns) c.$1], (_) => CellKind.header);
  for (final values in s.rows) {
    row(values, (c) => values[c] is String ? CellKind.text : s.columns[c].$2);
  }
  out.write('</sheetData></worksheet>');
  return out.toString();
}

final _control = RegExp('[\\x00-\\x08\\x0B\\x0C\\x0E-\\x1F\\uFFFE\\uFFFF]');

String _xml(String s) => s
    .replaceAll(_control, '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Reporte de paradas: una fila por parada, en orden cronológico.
List<SheetData> stopsReport(String device, Period period, List<Stop> stops) => [
      SheetData('Paradas', 'Reporte de paradas', ['Vehículo: $device', 'Período: ${period.longLabel}'], const [
        ('Día', CellKind.date, 13),
        ('Inicio', CellKind.time, 11),
        ('Día de fin', CellKind.date, 13),
        ('Fin', CellKind.time, 11),
        ('Duración (h:mm)', CellKind.duration, 17),
        ('Dirección', CellKind.text, 60),
        ('Latitud', CellKind.coordinate, 13),
        ('Longitud', CellKind.coordinate, 13),
      ], [
        for (final s in stops)
          [s.start, s.start, s.end, s.end, s.duration, s.address, s.latitude, s.longitude],
        ['Total', null, null, null, stops.fold<Duration>(Duration.zero, (sum, s) => sum + s.duration)],
      ]),
    ];

/// Reporte del recorrido: resumen por día y detalle de cada posición.
List<SheetData> routeReport(String device, Period period, List<Position> positions, List<Stop> stops) {
  final route = positions.where((p) => p.fixTime != null).toList();
  final notes = ['Vehículo: $device', 'Período: ${period.longLabel}'];
  final summary = <List<Object?>>[];
  var totalMeters = 0.0, totalMoving = Duration.zero;
  var start = 0;
  for (var i = 1; i <= route.length; i++) {
    final day = dayOf(route[start].fixTime!);
    if (i < route.length && dayOf(route[i].fixTime!) == day) continue;
    // Desde el último punto del día anterior, para no perder ese tramo.
    final part = route.sublist(start == 0 ? 0 : start - 1, i);
    final meters = routeMeters(part), moving = movingTime(part);
    totalMeters += meters;
    totalMoving += moving;
    summary.add([day, meters / 1000, moving, stops.where((s) => dayOf(s.start) == day).length]);
    start = i;
  }
  summary.add(['Total', totalMeters / 1000, totalMoving, stops.length]);
  return [
    SheetData('Resumen', 'Reporte de recorrido', notes, const [
      ('Día', CellKind.date, 13),
      ('Distancia (km)', CellKind.decimal, 16),
      ('En movimiento (h:mm)', CellKind.duration, 23),
      ('Paradas', CellKind.integer, 11),
    ], summary),
    SheetData('Detalle', 'Detalle del recorrido', notes, const [
      ('Fecha', CellKind.date, 13),
      ('Hora', CellKind.time, 11),
      ('Velocidad (km/h)', CellKind.integer, 18),
      ('Dirección', CellKind.text, 60),
      ('Latitud', CellKind.coordinate, 13),
      ('Longitud', CellKind.coordinate, 13),
    ], [
      for (final p in route)
        [p.fixTime, p.fixTime, p.speedKmh.round(), p.address, p.latitude, p.longitude],
    ]),
  ];
}
