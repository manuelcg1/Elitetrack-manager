import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:elite_track/excel.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/period.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/widgets/period_chooser.dart';

const _channel = MethodChannel('site.elitetrack.app/descargas');

/// Botón "Descargar…": abre la hoja, arma el Excel y lo guarda o lo comparte.
class DownloadButton extends StatefulWidget {
  final String label;

  /// "Paradas" o "Recorrido": título de la hoja y nombre del archivo.
  final String report;
  final String device;
  final Period period;
  final String contents;
  final List<SheetData> Function() sheets;

  const DownloadButton({
    super.key,
    required this.label,
    required this.report,
    required this.device,
    required this.period,
    required this.contents,
    required this.sheets,
  });

  @override
  State<DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends State<DownloadButton> {
  bool _busy = false;

  Future<void> _open() async {
    // Se arma con lo que había en pantalla al pulsar.
    final report = widget;
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _DownloadSheet(report),
    );
    if (save == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await buildExcel(report.sheets());
      final name = '${report.report} ${report.device} ${report.period.fileLabel}.xlsx'
          .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-');
      final file = File('${(await getTemporaryDirectory()).path}/$name');
      await file.writeAsBytes(bytes);
      if (save) {
        // "descargas", "elegida" (Android 9 o anterior: el usuario elige la
        // carpeta) o null si canceló.
        final where = await _channel.invokeMethod<String>('guardar', {'ruta': file.path, 'nombre': name});
        if (where != null) {
          showMessage(where == 'descargas' ? 'Guardado en Descargas: $name' : 'Guardado: $name');
        }
      } else {
        await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
      }
    } catch (_) {
      showMessage(save ? 'No se pudo guardar el Excel' : 'No se pudo compartir el Excel');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: _busy ? null : _open,
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2, color: Brand.greenMid))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  const BrandIcon(BrandIcons.download, size: 18, color: Brand.green, stroke: 2.2),
                  const SizedBox(width: 8),
                  Text(widget.label),
                ]),
        ),
      );
}

class _DownloadSheet extends StatelessWidget {
  final DownloadButton report;
  const _DownloadSheet(this.report);

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 13, height: 1.45, color: Brand.muted);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetTitle('Descargar reporte'),
        const SizedBox(height: 14),
        BrandCard(
          color: Brand.bg,
          radius: 14,
          shadow: false,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${report.report} · ${report.device}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(report.period.longLabel, style: small),
            const SizedBox(height: 4),
            Text(report.contents, style: small),
          ]),
        ),
        const SizedBox(height: 12),
        _option(context, true, BrandIcons.download, 'Guardar en el teléfono', 'Excel en la carpeta Descargas'),
        const SizedBox(height: 10),
        _option(context, false, BrandIcons.share, 'Compartir', 'WhatsApp, correo, Drive…'),
      ]),
    );
  }

  Widget _option(BuildContext context, bool save, BrandIcons icon, String title, String text) => Material(
        color: save ? Brand.navy : Brand.soft,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).pop(save),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              BrandIcon(icon, size: 22, color: save ? Brand.green : Brand.navy, stroke: 2.2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: save ? Colors.white : Brand.navy)),
                  const SizedBox(height: 2),
                  Text(text,
                      style: TextStyle(fontSize: 12, color: save ? Brand.onNavyMuted : Brand.muted)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
