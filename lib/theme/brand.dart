import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Colores, tipografías, íconos y piezas visuales de la marca EliteTrack.
/// Todo sale del prototipo aprobado ("EliteTrack: diseño de la app").
class Brand {
  Brand._();

  // Marca
  static const navy = Color(0xFF0B1F33);
  static const navy2 = Color(0xFF12304D);
  static const green = Color(0xFF39FF14); // acento sobre fondo oscuro
  static const greenDark = Color(0xFF167A06); // acento sobre fondo claro
  static const greenMid = Color(0xFF1E8C0A);
  static const greenTint = Color(0xFFDDF9D5);

  // Superficies y texto
  static const bg = Color(0xFFF4F7FA);
  static const surface = Colors.white;
  static const field = Color(0xFFF7F9FB);
  static const soft = Color(0xFFEAF0F6);
  static const border = Color(0xFFD5DEE7);
  static const divider = Color(0xFFE3E9EF);
  static const muted = Color(0xFF5B6B7C);
  static const onNavyMuted = Color(0xFFA9B8C8);

  // Estados
  static const red = Color(0xFFC62828);
  static const redTint = Color(0xFFFDECEC);
  static const redText = Color(0xFFA61B1B);
  static const badge = Color(0xFFD93636);
  static const amber = Color(0xFFB25E00);
  static const amberTint = Color(0xFFFFF3E0);
  static const amberText = Color(0xFF8A4B00);
  static const moving = Color(0xFF1FA83A);
  static const movingTint = Color(0xFFE3F6DF);
  static const offline = Color(0xFF8A97A5);
  static const offlineTint = Color(0xFFEEF1F4);

  static const display = 'SpaceGrotesk';
  static const body = 'Inter';

  static List<BoxShadow> shadow([double opacity = .08]) => [
        BoxShadow(
          color: navy.withValues(alpha: opacity),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

  static TextStyle title(double size, {Color color = navy}) => TextStyle(
        fontFamily: display,
        fontWeight: FontWeight.w700,
        fontSize: size,
        color: color,
        height: 1.15,
      );

  static ThemeData theme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: navy,
      brightness: Brightness.light,
    ).copyWith(
      primary: navy,
      onPrimary: Colors.white,
      secondary: greenDark,
      surface: surface,
      error: red,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: body,
      scaffoldBackgroundColor: bg,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: navy, displayColor: navy),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: navy,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: display,
          fontWeight: FontWeight.w700,
          fontSize: 22,
          color: navy,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: greenMid),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: navy,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentTextStyle: const TextStyle(fontFamily: body, color: Colors.white),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: title(20),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: greenDark,
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w600),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surface,
        headerBackgroundColor: navy,
        headerForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}

/// Íconos lineales propios de EliteTrack (trazo 24×24), los mismos del prototipo.
enum BrandIcons {
  home('M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z'),
  map('M9 4L3 6v14l6-2 6 2 6-2V4l-6 2-6-2zM9 4v14M15 6v14'),
  truck('M5 17a2 2 0 1 0 4 0a2 2 0 1 0-4 0M15 17a2 2 0 1 0 4 0a2 2 0 1 0-4 0M3 17V7h11v10M14 10h4l3 3v4h-2M9 17h6'),
  bell('M6 8a6 6 0 0 1 12 0c0 7 3 8 3 8H3s3-1 3-8M10 20a2 2 0 0 0 4 0'),
  grid('M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z'),
  user('M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4 21c0-4 3.6-7 8-7s8 3 8 7'),
  lock('M6.5 10h11a2.5 2.5 0 0 1 2.5 2.5v6a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 4 18.5v-6A2.5 2.5 0 0 1 6.5 10zM8 10V7a4 4 0 0 1 8 0v3'),
  eye('M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6'),
  eyeOff('M3 3l18 18M10.6 5.1A10 10 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.6 6.6C3.8 8.4 2 12 2 12s3.6 7 10 7a9.6 9.6 0 0 0 5.4-1.6M9.9 9.9a3 3 0 0 0 4.2 4.2'),
  arrowRight('M5 12h14M13 6l6 6-6 6'),
  chevronRight('M9 6l6 6-6 6'),
  chevronLeft('M15 6l-6 6 6 6'),
  chevronDown('M6 9l6 6 6-6'),
  shield('M12 3l8 3v6c0 4.5-3.4 8.3-8 9-4.6-.7-8-4.5-8-9V6z'),
  navigation('M12 3l7 17-7-4-7 4z'),
  search('M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M20 20l-4-4'),
  filter('M4 6h16M7 12h10M10 18h4'),
  crosshair('M12 7a5 5 0 1 0 0 10a5 5 0 1 0 0-10M12 2v3M12 19v3M2 12h3M19 12h3'),
  pin('M12 21s7-6.1 7-11a7 7 0 0 0-14 0c0 4.9 7 11 7 11zM12 7.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5'),
  route('M5 16a2 2 0 1 0 0 4a2 2 0 1 0 0-4M19 4a2 2 0 1 0 0 4a2 2 0 1 0 0-4M7 18h6a4 4 0 0 0 0-8h-2a4 4 0 0 1 0-8h6'),
  parking('M5 4h14a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1zM10 16V8h3a2.5 2.5 0 0 1 0 5h-3'),
  calendar('M5 5h14a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V6a1 1 0 0 1 1-1zM4 10h16M9 3v4M15 3v4'),
  play('M7 4l13 8-13 8z'),
  pause('M7 4h3v16H7zM14 4h3v16h-3z'),
  speed('M4 16a8 8 0 1 1 16 0M12 16l4-5'),
  signal('M5 12a7 7 0 0 1 14 0M8.5 12a3.5 3.5 0 0 1 7 0M12 12v8'),
  alert('M12 4l9 16H3zM12 10v4M12 17h.01'),
  power('M12 3v8M7 6.3a8 8 0 1 0 10 0'),
  key('M14 4a6 6 0 1 1-4.5 10L4 19.5V21h3v-2h2v-2h2l1.2-1.2A6 6 0 0 1 14 4zM16 8h.01'),
  sound('M11 5L6 9H3v6h3l5 4zM16 9a4 4 0 0 1 0 6M19 6a8 8 0 0 1 0 12'),
  settings('M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M19 12l2-1-1-3-2.3.3-1.4-1.4L16.6 5 13.7 4 12 6l-1.7-2-2.9 1 .3 2.3-1.4 1.4L4 8l-1 3 2 1-2 1 1 3 2.3-.3 1.4 1.4L7.4 19l2.9 1 1.7-2 1.7 2 2.9-1-.3-2.3 1.4-1.4L20 16l1-3z'),
  info('M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v6M12 7h.01'),
  logout('M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3M10 16l-4-4 4-4M6 12h10'),
  share('M12 15V4M8 8l4-4 4 4M5 12v7a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-7'),
  download('M12 4v11M7 10l5 5 5-5M5 20h14'),
  clock('M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2'),
  external('M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5'),
  refresh('M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5'),
  close('M6 6l12 12M18 6L6 18'),
  chat('M12 3a9 9 0 0 0-7.8 13.5L3 21l4.6-1.2A9 9 0 1 0 12 3zM8.5 9.5c.3 2.6 3.4 5.7 6 6l1.3-1.6-2-1-1 .8c-1-.5-2-1.5-2.5-2.5l.8-1-1-2z'),
  phone('M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2'),
  mail('M4 6h16v12H4zM4 7l8 6 8-6'),
  globe('M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M3 12h18M12 3c2.5 2.5 3.8 5.5 3.8 9s-1.3 6.5-3.8 9c-2.5-2.5-3.8-5.5-3.8-9S9.5 5.5 12 3'),
  rent('M4 7h16v12H4zM8 7V4h8v3M4 12h16'),
  sim('M7 3h7l4 4v14H7zM10 12h5v6h-5z'),
  broadcast('M5 12a7 7 0 0 1 14 0M8.5 12a3.5 3.5 0 0 1 7 0M12 12v9M8 21h8'),
  plug('M9 7V3M15 7V3M6 7h12v4a6 6 0 0 1-12 0zM12 17v4'),
  pulse('M3 12h4l3-7 4 14 3-7h4'),
  monitor('M5 4h14v11H5zM9 20h6M12 15v5'),
  headset('M4 14v-2a8 8 0 0 1 16 0v2M4 14h3v5H4zM17 14h3v5h-3z'),
  bars('M4 20V14M10 20V9M16 20V4M2 20h20'),
  book('M4 5a2 2 0 0 1 2-2h13v16H6a2 2 0 0 0-2 2zM4 21V5M8 7h7M8 11h5'),
  folder('M3 6a1 1 0 0 1 1-1h5l2 2h9a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z'),
  layers('M12 3l9 5-9 5-9-5zM3 13l9 5 9-5M3 17l9 5 9-5'),
  help('M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM9.5 9a2.5 2.5 0 0 1 5 .5c0 1.5-2.5 2-2.5 3.5M12 17h.01');

  final String path;
  const BrandIcons(this.path);
}

class BrandIcon extends StatelessWidget {
  final BrandIcons icon;
  final double size;
  final Color color;
  final double stroke;

  const BrandIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color = Brand.navy,
    this.stroke = 1.9,
  });

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
        'fill="none" stroke="${_hex(color)}" stroke-opacity="${color.a}" '
        'stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="${icon.path}"/></svg>';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

/// Ícono dentro de un cuadrado redondeado con tinte (filas de alertas, menús).
class IconTile extends StatelessWidget {
  final BrandIcons icon;
  final Color color;
  final Color background;
  final double size;

  const IconTile(this.icon,
      {super.key, this.color = Brand.navy, this.background = Brand.soft, this.size = 36});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        alignment: Alignment.center,
        child: BrandIcon(icon, size: size * .5, color: color),
      );
}

/// Tarjeta blanca de la marca.
class BrandCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final bool shadow;
  final Color color;

  const BrandCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.onTap,
    this.shadow = false,
    this.color = Brand.surface,
  });

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: shadow ? Brand.shadow() : null,
      ),
      child: Material(
        color: color,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Píldora de estado o de tipo de alerta.
class BrandPill extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  final Color? dot;

  const BrandPill(this.text,
      {super.key, required this.color, required this.background, this.dot});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ]),
      );
}

/// Chip seleccionable (Hoy / Ayer / 7 días …).
class BrandChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final BrandIcons? icon;

  const BrandChoice(
      {super.key, required this.label, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : Brand.navy;
    return Material(
      color: selected ? Brand.navy : Brand.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? Brand.navy : Brand.border, width: 1.5),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              BrandIcon(icon!, size: 15, color: fg, stroke: 2),
              const SizedBox(width: 6),
            ],
            Text(label,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
          ]),
        ),
      ),
    );
  }
}

/// Dato grande con su etiqueta (KPIs y estadísticas).
class StatBox extends StatelessWidget {
  final String value;
  final String label;
  final Color valueColor;
  final Color labelColor;
  final Color background;
  final double size;
  final VoidCallback? onTap;
  final bool shadow;

  const StatBox({
    super.key,
    required this.value,
    required this.label,
    this.valueColor = Brand.navy,
    this.labelColor = Brand.muted,
    this.background = Brand.surface,
    this.size = 20,
    this.onTap,
    this.shadow = false,
  });

  @override
  Widget build(BuildContext context) => BrandCard(
        color: background,
        radius: 14,
        shadow: shadow,
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: Brand.title(size, color: valueColor)),
            ),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: labelColor, fontWeight: FontWeight.w500)),
          ],
        ),
      );
}

/// Botón redondo blanco que flota sobre el mapa.
class MapButton extends StatelessWidget {
  final BrandIcons icon;
  final VoidCallback onTap;
  final String tooltip;
  final double size;

  const MapButton(
      {super.key, required this.icon, required this.onTap, required this.tooltip, this.size = 44});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: Brand.shadow(.15)),
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Center(child: BrandIcon(icon, size: 20)),
              ),
            ),
          ),
        ),
      );
}

/// Título de sección dentro de una lista.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Row(children: [
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Estado vacío o de error con el estilo de la marca.
class EmptyState extends StatelessWidget {
  final BrandIcons icon;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  const EmptyState(
      {super.key, required this.icon, required this.title, this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(icon, size: 56, background: Brand.soft, color: Brand.muted),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: Brand.title(18)),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(text!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Brand.muted, height: 1.4)),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      );
}
