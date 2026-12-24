import 'package:flutter/material.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/document_viewer_screen.dart';
import 'package:elite_track/theme/brand.dart';

/// Píldora del estado de un documento («Faltan 12 días», «Vencido hace 3 días»).
class DocStatusPill extends StatelessWidget {
  final VehicleDoc doc;
  final String? text;
  const DocStatusPill(this.doc, {super.key, this.text});

  @override
  Widget build(BuildContext context) =>
      BrandPill(text ?? doc.statusText, color: doc.status.color, background: doc.status.background);
}

/// Fila de un documento: tipo, fecha y estado.
class DocRow extends StatelessWidget {
  final VehicleDoc doc;
  const DocRow(this.doc, {super.key});

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.divider))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(doc.type, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            Text(doc.hasFile ? '${doc.dateText} · ${doc.extension}' : doc.dateText,
                style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ]),
        ),
        const SizedBox(width: 10),
        DocStatusPill(doc),
        const SizedBox(width: 8),
        if (doc.hasFile)
          const IconTile(BrandIcons.eye, size: 32, color: Brand.greenMid)
        else
          const SizedBox(width: 32),
      ]),
    );
    if (!doc.hasFile) return row;
    return Semantics(
      button: true,
      label: 'Ver ${doc.type}',
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => DocumentViewerScreen(doc: doc))),
        child: row,
      ),
    );
  }
}

/// Resumen corto: «1 vencido · 1 por vencer» o «Todo vigente».
String docSummary(List<VehicleDoc> docs) {
  final v = docs.where((d) => d.status == DocStatus.vencido).length;
  final p = docs.where((d) => d.status == DocStatus.porVencer).length;
  final f = docs.where((d) => d.status == DocStatus.falta).length;
  final parts = [
    if (v > 0) v == 1 ? '1 vencido' : '$v vencidos',
    if (p > 0) '$p por vencer',
    if (f > 0) f == 1 ? '1 falta cargar' : '$f faltan cargar',
  ];
  return parts.isEmpty ? 'Todo vigente' : parts.join(' · ');
}

/// Tarjeta «Documentos» del detalle del vehículo. Solo consulta.
class VehicleDocumentsCard extends StatefulWidget {
  final Device device;
  const VehicleDocumentsCard({super.key, required this.device});

  @override
  State<VehicleDocumentsCard> createState() => _VehicleDocumentsCardState();
}

class _VehicleDocumentsCardState extends State<VehicleDocumentsCard> {
  late Future<List<VehicleDoc>> _future = DocumentsStore.instance.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<VehicleDoc>>(
        future: _future,
        builder: (context, snap) {
          final docs = snap.hasData ? DocumentsStore.forDevice(snap.data!, widget.device) : null;
          Widget body;
          String? trailing;
          if (snap.hasError) {
            body = Row(children: [
              const Expanded(
                child: Text('No se pudieron cargar los documentos.',
                    style: TextStyle(fontSize: 13, color: Brand.muted)),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _future = DocumentsStore.instance.load(force: true)),
                child: const Text('Reintentar'),
              ),
            ]);
          } else if (docs == null) {
            body = const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            );
          } else if (docs.isEmpty) {
            body = const Text('Esta placa no tiene documentos registrados.',
                style: TextStyle(fontSize: 13, color: Brand.muted));
          } else {
            trailing = docSummary(docs);
            body = Column(children: [for (final d in docs) DocRow(d)]);
          }
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: BrandCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const BrandIcon(BrandIcons.book, size: 18, color: Brand.greenMid),
                  const SizedBox(width: 8),
                  const Text('Documentos',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  if (trailing != null)
                    Expanded(
                      child: Text(trailing,
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Brand.muted)),
                    ),
                ]),
                const SizedBox(height: 8),
                body,
                const SizedBox(height: 6),
                const Text('Toca un documento para verlo, descargarlo o compartirlo. Se cargan y renuevan en la plataforma web.',
                    style: TextStyle(fontSize: 12, color: Brand.muted, height: 1.4)),
              ]),
            ),
          );
        },
      );
}
