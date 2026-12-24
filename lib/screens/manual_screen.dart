import 'package:flutter/material.dart';

import 'package:elite_track/theme/brand.dart';

/// Bloque de contenido del manual.
sealed class _Block {
  const _Block();
}

class _P extends _Block {
  final String text;
  const _P(this.text);
}

class _Bullets extends _Block {
  final List<String> items;
  const _Bullets(this.items);
}

class _Steps extends _Block {
  final List<String> items;
  const _Steps(this.items);
}

class _Table extends _Block {
  final List<(String, String)> rows;
  const _Table(this.rows);
}

class _Sub extends _Block {
  final String text;
  const _Sub(this.text);
}

class _Section {
  final String title;
  final BrandIcons icon;
  final List<_Block> blocks;
  const _Section(this.title, this.icon, this.blocks);
}

/// Manual de usuario dentro de la app (funciona sin internet). El texto es el
/// del documento "Manual de usuario: app EliteTrack" aprobado por EliteTrack.
/// En los textos, **así** se muestra en negrita.
const _sections = [
  _Section('Introducción', BrandIcons.info, [
    _P('La app EliteTrack muestra tus vehículos en tiempo real, sus recorridos, sus paradas y las alertas que se generan, y te avisa con un sonido propio cuando ocurre una alerta.'),
    _Bullets([
      '**Teléfono:** Android con internet (datos móviles o wifi).',
      '**Cuenta:** el usuario y la contraseña que te entregó EliteTrack. Es la misma cuenta de la plataforma web.',
      '**Lo que ves:** solo los vehículos, geocercas y alertas que la empresa asignó a tu usuario.',
      '**Permisos del teléfono:** acepta las notificaciones cuando la app las pida; sin ese permiso no recibirás los avisos de alerta.',
    ]),
  ]),
  _Section('Iniciar sesión', BrandIcons.lock, [
    _Steps([
      'Abre la app EliteTrack. Verás la pantalla de carga con el logo y luego la de inicio de sesión.',
      'Escribe tu correo o usuario y tu contraseña. El ícono del ojo muestra u oculta la contraseña.',
      'Pulsa **Ingresar**. La sesión queda guardada: no tendrás que volver a ingresar cada vez que abras la app.',
    ]),
    _P('**¿Olvidaste tu contraseña?** Pulsa el enlace debajo del botón. Si el servidor tiene el correo activo, se abre la página para recuperarla; si no, la app te indica que contactes a soporte.'),
    _P('Al iniciar sesión por primera vez, la app pide permiso para mostrar notificaciones. Elige **Permitir**.'),
  ]),
  _Section('Inicio y navegación', BrandIcons.home, [
    _P('La barra inferior tiene cinco pestañas. La pestaña Alertas muestra un número rojo con las alertas del día.'),
    _Table([
      ('Inicio', 'Resumen de la flota: vehículos en movimiento, detenidos y conectando, y las alertas de hoy'),
      ('Mapa', 'Todos los vehículos en tiempo real, con búsqueda, filtros y geocercas'),
      ('Vehículos', 'Lista de unidades con su estado; desde aquí se abre el detalle de cada una'),
      ('Alertas', 'Alertas generadas por las alertas configuradas en la plataforma'),
      ('Más', 'Recorridos, paradas, notificaciones, ayuda y soporte, y cerrar sesión'),
    ]),
    _P('En **Inicio**, toca un estado (por ejemplo, Conectando) para ver la lista de esos vehículos, o **Ver mapa en vivo** para ir al mapa.'),
    _P('Más abajo están las soluciones de EliteTrack. En **¿Por qué elegir EliteTrack?**, toca cada punto para abrir o cerrar su información.'),
    _P('Los colores del estado de cada vehículo son los mismos en toda la app: verde en movimiento, azul oscuro detenido, gris conectando y rojo con alerta.'),
  ]),
  _Section('Mapa en vivo y geocercas', BrandIcons.map, [
    _P('El mapa muestra cada vehículo en su última posición y los mueve solos a medida que llegan datos; no hace falta actualizar.'),
    _Bullets([
      '**Buscar:** escribe el nombre o la placa en la barra superior.',
      '**Filtrar:** el botón de filtro muestra solo los vehículos en movimiento, detenidos, conectando o con alerta. Las etiquetas debajo de la barra indican cuántos hay de cada estado.',
      '**Ver un vehículo:** tócalo en el mapa. Abajo aparece un panel con su estado, velocidad y dirección, y los botones Detalle, Recorrido y Alertas.',
      '**Ver toda la flota:** el botón de mira vuelve a encuadrar todos los vehículos.',
      '**Mapa híbrido:** el botón del globo cambia entre el mapa de calles y el híbrido, que muestra la imagen satelital con calles y nombres. También está en el mapa del detalle del vehículo, y la app recuerda tu elección.',
    ]),
    _Sub('Geocercas'),
    _P('El botón de capas aparece solo si tu usuario tiene geocercas asignadas en la plataforma. Al pulsarlo se abre la lista de geocercas:'),
    _Steps([
      'Usa el buscador para encontrar una geocerca o una carpeta por su nombre.',
      'Activa el interruptor de una geocerca para mostrarla en el mapa; las demás no cambian.',
      'Activa el interruptor de una carpeta para mostrar todas las geocercas que contiene. Cada carpeta indica cuántas de sus geocercas están visibles.',
      '**Mostrar todas** enciende o apaga todas las geocercas a la vez.',
    ]),
    _P('Las carpetas son las mismas de la plataforma web. La app recuerda qué geocercas dejaste visibles, y el botón de capas muestra cuántas hay encendidas.'),
  ]),
  _Section('Vehículos', BrandIcons.truck, [
    _P('La pestaña **Vehículos** lista todas tus unidades con su estado, hace cuánto se actualizó y cuántas alertas tuvo hoy. Arriba puedes filtrar por estado. Toca una unidad para abrir su detalle.'),
    _Sub('Detalle del vehículo'),
    _P('Muestra el mapa con su posición, la dirección, la velocidad, los kilómetros recorridos hoy y si el motor está encendido. Tiene cuatro accesos:'),
    _Table([
      ('Seguir en vivo', 'Abre el mapa centrado en la unidad y la sigue mientras se mueve'),
      ('Recorrido', 'Muestra la ruta del período que elijas y permite reproducirla'),
      ('Alertas', 'Lista las alertas de esa unidad'),
      ('Paradas', 'Lista dónde y cuánto tiempo se detuvo'),
    ]),
    _Sub('Recorrido'),
    _Steps([
      'Elige Hoy, Ayer o **Elegir fechas y horas**: toca el primer día y el último (hasta 7 días) y ajusta la hora inicial y la final.',
      'La ruta aparece en el mapa con la distancia total y el tiempo en movimiento.',
      'Pulsa reproducir para ver el trayecto. Cambia la velocidad entre x1, x4, x8 y x16 (y x64 si elegiste varios días) y arrastra la barra para ir a un momento.',
      'Pulsa **Descargar recorrido** para obtener un Excel con el resumen por día y el detalle de cada posición.',
    ]),
    _Sub('Paradas'),
    _P('Elige Hoy, Ayer o **Elegir fechas y horas** (hasta 31 días). Verás las paradas agrupadas por día, con su hora de inicio y fin y su duración, además del total detenido y la parada más larga. Para ver un solo día, toca dos veces la misma fecha. **Descargar paradas** genera un Excel: puedes guardarlo en la carpeta Descargas o compartirlo por WhatsApp o correo.'),
    _Sub('Apagado del motor'),
    _P('La tarjeta **Control del motor** aparece en el detalle solo si la plataforma tiene configurado un comando de apagado para esa unidad y tu usuario puede usarlo.'),
    _Steps([
      'Pulsa **Apagar motor**.',
      'Lee la confirmación. Si el vehículo está en movimiento, la app muestra un aviso con su velocidad.',
      'Pulsa **Sí, apagar**. La app indica «Comando enviado al equipo» con la hora.',
    ]),
    _P('Si el equipo está desconectado, el comando queda en espera y se envía cuando vuelva a conectarse. **Restablecer** aparece si también hay un comando para volver a habilitar el motor.'),
  ]),
  _Section('Alertas y notificaciones', BrandIcons.bell, [
    _P('La pestaña **Alertas** muestra solo los eventos generados por las alertas configuradas en el módulo de Alertas de la plataforma, de los vehículos asignados a tu usuario. Otros eventos del equipo, como encendido o apagado, no aparecen si no hay una alerta configurada para ellos.'),
    _Bullets([
      '**Período:** elige Hoy, 7 días o 30 días. Arriba ves el total y cuántas hubo de cada tipo.',
      '**Por vehículo / Todas:** agrupa las alertas por unidad o muestra la lista completa, de la más reciente a la más antigua.',
      '**Ubicación:** toca una alerta para ver en el mapa el punto exacto donde se generó. **Cómo llegar** abre la ruta en tu app de mapas.',
      '**Actualizar:** desliza la lista hacia abajo. La lista también se actualiza sola cuando llega un aviso.',
    ]),
    _P('Las alertas en la app son solo de consulta: se reconocen y se atienden desde la plataforma web.'),
    _Sub('Avisos en el teléfono'),
    _P('Cuando se genera una alerta llega un aviso con el sonido de EliteTrack y el logo de la empresa, aunque la app esté cerrada. Al tocar el aviso se abre la ubicación de la alerta.'),
    _P('En **Más → Notificaciones y sonido**:'),
    _Bullets([
      '**Probar sonido de alerta** muestra un aviso de prueba para comprobar que suena.',
      '**Copiar token de notificaciones** es solo para soporte: úsalo únicamente si soporte te lo pide.',
    ]),
    _P('Si no te llegan avisos, revisa en los ajustes del teléfono que las notificaciones de EliteTrack estén permitidas y que la app no tenga restringido el uso de batería.'),
  ]),
  _Section('Documentos de los vehículos', BrandIcons.book, [
    _P('Aparece solo si tu rol tiene la pantalla **Documentos** del módulo Gestión. Los documentos se cargan y renuevan en la plataforma web.'),
    _Bullets([
      '**En el detalle de cada vehículo:** la tarjeta Documentos muestra cada tipo (SOAT, revisión técnica y otros) con su fecha y cuántos días faltan o hace cuánto venció.',
      '**En Más › Documentos:** el total de vencidos, por vencer y vigentes. Toca uno para filtrar, busca una placa y toca un vehículo para ver sus documentos.',
      '**Ver, descargar o compartir:** toca un documento para abrirlo a pantalla completa (pellizca para acercar). **Descargar** lo guarda en la carpeta Descargas y **Compartir** lo envía por WhatsApp, correo u otra app. Los que faltan cargar no se pueden abrir.',
    ]),
    _Table([
      ('Vencido', 'Ya pasó la fecha de vencimiento'),
      ('Por vencer', 'Vence en 30 días o menos'),
      ('Vigente', 'Vence en más de 30 días o no vence'),
      ('Falta cargar', 'La empresa aún no subió ese documento'),
    ]),
  ]),
  _Section('Más: cuenta, ayuda y soporte', BrandIcons.grid, [
    _P('La pestaña **Más** muestra tu nombre, tu correo y tu tipo de cuenta, y estas opciones:'),
    _Table([
      ('Recorridos', 'Ruta de cualquier vehículo en las fechas que elijas, con reproducción y descarga'),
      ('Paradas', 'Dónde y cuánto se detuvo cada vehículo, con descarga'),
      ('Alertas por vehículo', 'Cuántas alertas tuvo cada unidad'),
      ('Notificaciones y sonido', 'Prueba del sonido de las alertas'),
      ('Ayuda y soporte', 'WhatsApp, llamada, correo, web de EliteTrack y este manual'),
      ('Administración', 'Solo administradores: abre la plataforma web dentro de la app'),
      ('Acerca de', 'Versión y licencias'),
      ('Cerrar sesión', 'Sale de tu cuenta; dejarás de recibir alertas en este teléfono'),
    ]),
    _Sub('Ayuda y soporte'),
    _Bullets([
      '**WhatsApp:** +51 957 262 087, con un mensaje listo que incluye tu usuario.',
      '**Llamar:** +51 957 262 087.',
      '**Correo:** contacto@elitetrack.site.',
      '**Plataforma web:** https://app.elitetrack.site/.',
      '**Manual de usuario:** esta guía.',
    ]),
  ]),
  _Section('Preguntas frecuentes', BrandIcons.help, [
    _P('**No veo un vehículo.** La app muestra solo las unidades asignadas a tu usuario. Pide a EliteTrack que te la asigne.'),
    _P('**Un vehículo aparece «Conectando».** El equipo GPS no envía datos hace un rato, por ejemplo en una zona sin cobertura, en un sótano o con el vehículo apagado mucho tiempo. No significa que esté malogrado: al recuperar la señal envía su posición y el estado se actualiza solo. Mientras tanto, la última posición sigue en el mapa.'),
    _P('**No me llegan los avisos.** Comprueba que las notificaciones estén permitidas, prueba el sonido en Más → Notificaciones y sonido y quita la restricción de batería de la app. Si sigue igual, escribe a soporte.'),
    _P('**Toqué una alerta y dice «Ubicación no disponible».** Esa alerta no tiene una posición guardada en el servidor.'),
    _P('**No aparece el botón de geocercas o el de apagado del motor.** Tu usuario no tiene geocercas asignadas, o la unidad no tiene un comando de apagado configurado para ti. Lo habilita EliteTrack desde la plataforma.'),
    _P('**Cambié de usuario en el mismo teléfono.** Al entrar con otra cuenta, la app borra el historial de avisos del usuario anterior.'),
  ]),
];

/// Manual de usuario: secciones plegables con buscador.
class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  String _query = '';

  static String _plain(_Block b) => switch (b) {
        _P(:final text) || _Sub(:final text) => text,
        _Bullets(:final items) || _Steps(:final items) => items.join(' '),
        _Table(:final rows) => rows.map((r) => '${r.$1} ${r.$2}').join(' '),
      }
          .replaceAll('**', '')
          .toLowerCase();

  @override
  Widget build(BuildContext context) {
    final sections = _query.isEmpty
        ? _sections
        : _sections
            .where((s) =>
                s.title.toLowerCase().contains(_query) || s.blocks.any((b) => _plain(b).contains(_query)))
            .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Manual de usuario')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Buscar en el manual',
              prefixIcon: const Padding(
                padding: EdgeInsets.all(12),
                child: BrandIcon(BrandIcons.search, size: 18, color: Brand.muted),
              ),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          if (sections.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('Sin resultados.', textAlign: TextAlign.center, style: TextStyle(color: Brand.muted)),
            ),
          for (final s in sections)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BrandCard(
                radius: 16,
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: PageStorageKey('${s.title}$_query'),
                    initiallyExpanded: _query.isNotEmpty,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                    trailing: const RotatedBox(
                      quarterTurns: 1,
                      child: BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
                    ),
                    leading: IconTile(s.icon, color: Brand.greenDark, background: Brand.greenTint, size: 36),
                    title: Text(s.title,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Brand.navy)),
                    children: [for (final b in s.blocks) _block(b)],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static const _body = TextStyle(fontSize: 14, color: Brand.navy, height: 1.45);

  /// Texto con **negritas**.
  static Widget _rich(String text, {TextStyle style = _body}) {
    final parts = text.split('**');
    return Text.rich(TextSpan(style: style, children: [
      for (var i = 0; i < parts.length; i++)
        TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
    ]));
  }

  Widget _block(_Block b) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: switch (b) {
          _P(:final text) => _rich(text),
          _Sub(:final text) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(text, style: Brand.title(16)),
            ),
          _Bullets(:final items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(top: 8, right: 10),
                      decoration: const BoxDecoration(color: Brand.greenMid, shape: BoxShape.circle),
                    ),
                    Expanded(child: _rich(item)),
                  ]),
                ),
            ]),
          _Steps(:final items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(right: 10),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Brand.navy, shape: BoxShape.circle),
                      child: Text('${i + 1}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Brand.green)),
                    ),
                    Expanded(child: _rich(items[i])),
                  ]),
                ),
            ]),
          _Table(:final rows) => Container(
              decoration: BoxDecoration(
                border: Border.all(color: Brand.divider),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(children: [
                for (var i = 0; i < rows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      border: i == 0 ? null : const Border(top: BorderSide(color: Brand.divider)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: 112,
                        child: Text(rows[i].$1,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Brand.navy)),
                      ),
                      Expanded(
                          child: Text(rows[i].$2,
                              style: const TextStyle(fontSize: 13, color: Brand.muted, height: 1.35))),
                    ]),
                  ),
              ]),
            ),
        },
      );
}
