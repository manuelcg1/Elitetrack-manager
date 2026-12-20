import 'package:flutter/material.dart';

import 'package:elite_track/documents.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/widgets/document_widgets.dart';

/// Documentos de los vehículos asignados: resumen por estado, búsqueda por
/// placa y el detalle de cada vehículo al tocarlo. Solo consulta.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  late Future<List<VehicleDoc>> _future = DocumentsStore.instance.load();
  DocStatus? _filter;
  String _query = '';
  String? _open;

  Future<void> _reload() async {
    final next = DocumentsStore.instance.load(force: true);
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Documentos')),
        body: FutureBuilder<List<VehicleDoc>>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return EmptyState(
                icon: BrandIcons.book,
                title: 'No se pudieron cargar',
                text: 'Revisa tu conexión e inténtalo de nuevo.',
                action: 'Reintentar',
                onAction: _reload,
              );
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return RefreshIndicator(onRefresh: _reload, child: _content(snap.data!));
          },
        ),
      );

  Widget _content(List<VehicleDoc> all) {
    final groups = DocumentsStore.byPlate(all);
    final q = plateKey(_query);
    final plates = groups.keys
        .where((p) => q.isEmpty || plateKey(p).contains(q))
        .where((p) => _filter == null || groups[p]!.any((d) => d.status == _filter))
        .toList()
      ..sort((a, b) {
        final wa = groups[a]!.first, wb = groups[b]!.first;
        final s = wa.status.index.compareTo(wb.status.index);
        if (s != 0) return s;
        final d = (wa.daysLeft ?? 1 << 30).compareTo(wb.daysLeft ?? 1 << 30);
        return d != 0 ? d : a.compareTo(b);
      });
    int count(DocStatus s) => all.where((d) => d.status == s).length;
    final filterText = switch (_filter) {
      DocStatus.vencido => ' con documentos vencidos',
      DocStatus.porVencer => ' con documentos por vencer',
      DocStatus.vigente => ' con documentos vigentes',
      _ => ' asignados',
    };
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        Row(children: [
          for (final (s, label) in [
            (DocStatus.vencido, 'Vencidos'),
            (DocStatus.porVencer, 'Por vencer'),
            (DocStatus.vigente, 'Vigentes'),
          ]) ...[
            if (s != DocStatus.vencido) const SizedBox(width: 8),
            Expanded(child: _countCard(s, label, count(s))),
          ],
        ]),
        const SizedBox(height: 12),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: 'Buscar placa',
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Brand.greenMid, width: 1.5)),
            prefixIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: BrandIcon(BrandIcons.search, size: 18, color: Brand.muted),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
            '${plates.length} ${plates.length == 1 ? 'vehículo' : 'vehículos'}$filterText. '
            'Toca uno para ver sus documentos.',
            style: const TextStyle(fontSize: 13, color: Brand.muted)),
        const SizedBox(height: 10),
        if (plates.isEmpty)
          EmptyState(
            icon: BrandIcons.book,
            title: all.isEmpty ? 'Sin documentos' : 'Ningún vehículo coincide',
            text: all.isEmpty ? 'Tus vehículos aún no tienen documentos registrados.' : null,
          ),
        for (final p in plates) ...[
          _vehicle(p, groups[p]!),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _countCard(DocStatus s, String label, int n) {
    final selected = _filter == s;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _filter = selected ? null : s),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? s.color : Colors.transparent, width: 1.5),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$n', style: Brand.title(22, color: n == 0 ? Brand.muted : s.color)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ]),
        ),
      ),
    );
  }

  Widget _vehicle(String plate, List<VehicleDoc> docs) {
    final open = _open == plate;
    final worst = docs.first;
    final allOk = docs.every((d) => d.status == DocStatus.vigente);
    return BrandCard(
      radius: 16,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => setState(() => _open = open ? null : plate),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(plate, style: Brand.title(17))),
                DocStatusPill(worst, text: allOk ? 'Al día' : null),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const BrandIcon(BrandIcons.chevronDown, size: 18, color: Brand.muted),
                ),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in docs)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: d.status.background, borderRadius: BorderRadius.circular(8)),
                    child: Text(d.type,
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600, color: d.status.color)),
                  ),
              ]),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Column(children: [for (final d in docs) DocRow(d)]),
          ),
      ]),
    );
  }
}
