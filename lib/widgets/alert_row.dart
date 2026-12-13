import 'package:flutter/material.dart';

import 'package:elite_track/event_navigation.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/theme/brand.dart';

BrandIcons alertIcon(AlertItem a) {
  final t = a.type.toLowerCase();
  if (t.contains('jammer') || t.contains('interferencia') || t.contains('antena')) {
    return BrandIcons.signal;
  }
  if (t.contains('velocidad')) return BrandIcons.speed;
  if (t.contains('energía') || t.contains('batería') || t.contains('apagado') ||
      t.contains('encendido')) {
    return BrandIcons.power;
  }
  if (t.contains('geocerca')) return BrandIcons.pin;
  if (t.contains('sos') || t.contains('alarma')) return BrandIcons.alert;
  if (t.contains('detenido') || t.contains('estacion')) return BrandIcons.parking;
  if (t.contains('movimiento')) return BrandIcons.navigation;
  return a.level.icon;
}

/// Fila de alerta: ícono con tinte del nivel, título, vehículo y hora.
class AlertRow extends StatelessWidget {
  final AlertItem item;
  final bool showDevice;
  final bool relativeTime;

  /// Sin tarjeta propia (para ir dentro de otra tarjeta).
  final bool flat;

  const AlertRow(this.item,
      {super.key, this.showDevice = true, this.relativeTime = true, this.flat = false});

  @override
  Widget build(BuildContext context) {
    final when = relativeTime ? ago(item.time) : whenLabel(item.time);
    final sub = [if (showDevice && item.subtitle.isNotEmpty) item.subtitle, when].join(' · ');
    final VoidCallback? onTap = item.positionId != null
        ? () => openAlertLocation(item)
        : item.eventId == null
            ? null
            : () => openEventLocation(item.eventId!);
    final row = Row(children: [
        IconTile(alertIcon(item), color: item.level.color, background: item.level.tint),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ]),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 6),
          const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
        ],
      ]);
    if (flat) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: row),
      );
    }
    return BrandCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: row,
    );
  }
}

/// Conteo por tipo de alerta, ordenado de mayor a menor.
List<MapEntry<String, List<AlertItem>>> groupByType(List<AlertItem> items) {
  final map = <String, List<AlertItem>>{};
  for (final a in items) {
    map.putIfAbsent(a.type, () => []).add(a);
  }
  return map.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
}
