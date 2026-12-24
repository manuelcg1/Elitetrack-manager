import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/widgets/document_widgets.dart';

const _channel = MethodChannel('site.elitetrack.app/descargas');

/// Un documento a pantalla completa, con Descargar y Compartir. El archivo se
/// baja solo al abrir esta pantalla; los PDF se dibujan página por página con
/// el lector de Android, fuera del hilo de la interfaz.
class DocumentViewerScreen extends StatefulWidget {
  final VehicleDoc doc;
  const DocumentViewerScreen({super.key, required this.doc});

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  File? _file;
  Object? _error;
  double? _progress;
  int? _pages;
  int _page = 0;
  bool _busy = false;
  final _rendered = <int, Future<Uint8List>>{};

  VehicleDoc get doc => widget.doc;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_pages != null) _channel.invokeMethod('pdfCerrar').catchError((_) => null);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _progress = null;
    });
    try {
      final file = await DocumentsStore.instance.file(doc, onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      int? pages;
      if (doc.isPdf) {
        pages = await _channel.invokeMethod<int>('pdfPaginas', {'ruta': file.path});
      }
      if (!mounted) return;
      setState(() {
        _file = file;
        _pages = pages;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Página ya dibujada, al ancho de la pantalla; se guardan solo las cercanas.
  Future<Uint8List> _render(int index, int width) {
    _rendered.removeWhere((k, _) => (k - index).abs() > 2);
    return _rendered[index] ??= _channel
        .invokeMethod<Uint8List>('pdfPagina', {'ruta': _file!.path, 'indice': index, 'ancho': width})
        .then((b) => b!);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final where = await _channel.invokeMethod<String>(
          'guardar', {'ruta': _file!.path, 'nombre': doc.fileName, 'tipo': doc.mime});
      if (where != null) {
        showMessage(where == 'descargas'
            ? 'Guardado en Descargas: ${doc.fileName}'
            : 'Guardado: ${doc.fileName}');
      }
    } catch (_) {
      showMessage('No se pudo guardar el documento');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      await SharePlus.instance.share(ShareParams(
          files: [XFile(_file!.path, mimeType: doc.mime, name: doc.fileName)],
          fileNameOverrides: [doc.fileName]));
    } catch (_) {
      showMessage('No se pudo compartir el documento');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _file != null && !_busy;
    final pagesText = _pages == null
        ? ''
        : _pages == 1
            ? ' · 1 página'
            : ' · $_pages páginas';
    return Scaffold(
      backgroundColor: const Color(0xFFE9EEF3),
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(doc.type, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${doc.plate} · ${doc.extension}$pagesText',
              style: const TextStyle(fontSize: 12, color: Brand.muted, fontWeight: FontWeight.w400)),
        ]),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: BrandCard(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (doc.number?.isNotEmpty ?? false) ...[
                    Text('N.º ${doc.number}', style: const TextStyle(fontSize: 12, color: Brand.muted)),
                    const SizedBox(height: 3),
                  ],
                  Text(doc.dateText, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 10),
              DocStatusPill(doc),
            ]),
          ),
        ),
        Expanded(child: _body()),
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: ready ? _share : null,
                  icon: const BrandIcon(BrandIcons.share, size: 18, color: Brand.navy),
                  label: const Text('Compartir'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Brand.navy,
                    side: const BorderSide(color: Brand.border, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: ready ? _save : null,
                  icon: const BrandIcon(BrandIcons.download, size: 18, color: Brand.green, stroke: 2.2),
                  label: const Text('Descargar'),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _body() {
    if (_error != null) {
      return EmptyState(
        icon: BrandIcons.book,
        title: 'No se pudo abrir',
        text: 'Revisa tu conexión e inténtalo de nuevo.',
        action: 'Reintentar',
        onAction: _load,
      );
    }
    final file = _file;
    if (file == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: _progress, minHeight: 4),
            const SizedBox(height: 12),
            Text(_progress == null ? 'Abriendo documento…' : 'Bajando ${(_progress! * 100).round()} %',
                style: const TextStyle(fontSize: 13, color: Brand.muted)),
          ]),
        ),
      );
    }
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final pages = _pages;
    if (pages == null) {
      return LayoutBuilder(
        builder: (context, box) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Image.file(file,
                  cacheWidth: (box.maxWidth * dpr).round(),
                  errorBuilder: (_, _, _) => const Text('No se pudo mostrar la imagen',
                      style: TextStyle(color: Brand.muted))),
            ),
          ),
        ),
      );
    }
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final width = ((box.maxWidth - 32) * dpr).round();
          return PageView.builder(
            itemCount: pages,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => InteractiveViewer(
              maxScale: 5,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FutureBuilder<Uint8List>(
                    future: _render(i, width),
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return const Text('No se pudo mostrar esta página',
                            style: TextStyle(color: Brand.muted));
                      }
                      if (!snap.hasData) return const CircularProgressIndicator();
                      return DecoratedBox(
                        decoration: BoxDecoration(boxShadow: Brand.shadow()),
                        child: Image.memory(snap.data!, gaplessPlayback: true),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        }),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
            pages > 1
                ? 'Página ${_page + 1} de $pages · pellizca para acercar, desliza para cambiar de página'
                : 'Pellizca para acercar',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Brand.muted)),
      ),
    ]);
  }
}
