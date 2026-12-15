import 'dart:async';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'colectivosyrutas.dart';
import 'map_data.dart';
import 'map_storage.dart';
import 'utils/map_launcher.dart';
import 'widgets/resena_modal.dart';
import 'widgets/ruta_map.dart';

class LugaresConocerScreen extends StatefulWidget {
  const LugaresConocerScreen({super.key});

  @override
  State<LugaresConocerScreen> createState() => _LugaresConocerScreenState();
}

class _LugaresConocerScreenState extends State<LugaresConocerScreen> {
  // Paleta base claro / oscuro
  static const Color _lightBg = Color(0xFFF6F5FA);
  static const Color _darkBg = Color(0xFF121118);

  static const Color _lightSurface = Colors.white;
  static const Color _darkSurface = Color(0xFF1E1C28);

  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _darkVioletAccent = Color(0xFFB794F4);

  static const Color _lightText = Color(0xFF1F1D2B);
  static const Color _darkText = Color(0xFFF3F1F8);

  static const Color _lightMuted = Color(0xFF6E6B7B);
  static const Color _darkMuted = Color(0xFFA5A0B8);

  bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  Color _bg(BuildContext context) => _isDark(context) ? _darkBg : _lightBg;

  Color _surface(BuildContext context) =>
      _isDark(context) ? _darkSurface : _lightSurface;

  Color _text(BuildContext context) =>
      _isDark(context) ? _darkText : _lightText;

  Color _muted(BuildContext context) =>
      _isDark(context) ? _darkMuted : _lightMuted;

  Color _accent(BuildContext context) =>
      _isDark(context) ? _darkVioletAccent : _primaryViolet;

  Color _border(BuildContext context) =>
      _isDark(context) ? Colors.white12 : Colors.black12;

  final MapStorage _storage = MapStorage();
  final GlobalKey<RutaMapState> _mapKey = GlobalKey<RutaMapState>();
  final TextEditingController _busquedaCtrl = TextEditingController();

  List<PuntoInteres> _todosLosPuntos = [];
  List<PuntoInteres> _lugaresFiltrados = [];
  List<CategoriaLugar> _categorias = [];
  StreamSubscription? _subPuntos;
  StreamSubscription? _subCategorias;

  PuntoInteres? _lugarSeleccionado;
  String _categoriaSeleccionada = 'gastronomia';

  bool _mapaMaximizado = false;

  List<CategoriaLugar> get _categoriasParaUI =>
      _categorias.isNotEmpty ? _categorias : CategoriasDefault.lista;

  bool get _esAdmin =>
      FirebaseAuth.instance.currentUser?.email == 'admin@pacha.com';

  String get _currentUserId {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return '';
    if (user.uid.isNotEmpty) return user.uid;
    return user.email ?? '';
  }

  bool _esMiResena(Resena r) {
    final id = _currentUserId;
    if (id.isEmpty || r.usuarioId.isEmpty) return false;
    return r.usuarioId == id;
  }

  bool _permiteResenas(String subCategoria) {
    for (final cat in _categoriasParaUI) {
      if (cat.id == subCategoria) return cat.permiteResenas;
    }
    return false;
  }

  CategoriaLugar? _buscarCategoria(String id) {
    for (final cat in _categoriasParaUI) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _subPuntos = _storage.streamPuntos().listen(
      (data) {
        if (!mounted) return;
        setState(() {
          _todosLosPuntos = data;
          _actualizarListaFiltrada();
        });
      },
      onError: (e) {
        debugPrint('Error streamPuntos: $e');
      },
    );

    _storage.inicializarCategoriasDefault();
    _subCategorias = _storage.streamCategorias().listen(
      (data) {
        if (!mounted) return;
        setState(() {
          _categorias = data;
          if (data.isNotEmpty &&
              !data.any((c) => c.id == _categoriaSeleccionada)) {
            _categoriaSeleccionada = data.first.id;
            _actualizarListaFiltrada();
          }
        });
      },
      onError: (e) {
        debugPrint('Error streamCategorias: $e');
      },
    );
  }

  @override
  void dispose() {
    _subPuntos?.cancel();
    _subCategorias?.cancel();
    _busquedaCtrl.dispose();
    super.dispose();
  }

  void _toggleMapaMaximizado() {
    setState(() => _mapaMaximizado = !_mapaMaximizado);
  }

  void _irAlMenu() {
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/menu',
      (route) => false,
    );
  }

  void _manejarBack(bool didPop, dynamic result) {
    if (didPop) return;
    if (_mapaMaximizado) {
      setState(() => _mapaMaximizado = false);
      return;
    }
    if (_lugarSeleccionado != null) {
      setState(() => _lugarSeleccionado = null);
      return;
    }
  }

  void _actualizarListaFiltrada() {
    final query = _busquedaCtrl.text.trim().toLowerCase();
    _lugaresFiltrados = _todosLosPuntos
        .where(
          (p) =>
              p.categoria == 'lugar' &&
              p.categoriaLugar == _categoriaSeleccionada &&
              (query.isEmpty || p.nombre.toLowerCase().contains(query)),
        )
        .toList();

    if (_lugarSeleccionado != null &&
        !_lugaresFiltrados.any((e) => e.id == _lugarSeleccionado!.id)) {
      _lugarSeleccionado = null;
    }
  }

  static int? _parseHoraAtencion(String raw) {
    var clean = raw.toLowerCase().replaceAll('.', '').trim();
    final isPM = clean.contains('pm');
    final isAM = clean.contains('am');
    clean = clean.replaceAll('am', '').replaceAll('pm', '').trim();

    final parts = clean.split(':');
    if (parts.isEmpty) return null;

    final hr = int.tryParse(parts[0]);
    if (hr == null) return null;
    final mn = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

    if (hr < 0 || hr > 23 || mn < 0 || mn > 59) return null;

    if (isPM || isAM) {
      if (hr < 1 || hr > 12) return null;
      var h = hr % 12;
      if (isPM) h += 12;
      return h * 60 + mn;
    }
    return hr * 60 + mn;
  }

  bool _estaAbierto(PuntoInteres lugar) {
    if (lugar.horarios.isEmpty) return true;

    final now = DateTime.now();
    final dias = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final diaHoy = dias[now.weekday - 1];
    final ahoraMin = now.hour * 60 + now.minute;

    for (final h in lugar.horarios.where((h) => h.dia == diaHoy)) {
      final ini = _parseHoraAtencion(h.apertura);
      final fin = _parseHoraAtencion(h.cierre);
      if (ini == null || fin == null) continue;

      if (ini == fin) return true;
      if (fin < ini) {
        if (ahoraMin >= ini || ahoraMin <= fin) return true;
      } else {
        if (ahoraMin >= ini && ahoraMin <= fin) return true;
      }
    }
    return false;
  }

  List<Resena> _resenasOrdenadas(List<Resena> resenas) {
    final copia = List<Resena>.from(resenas);
    copia.sort((a, b) {
      final fa = a.fecha ?? 0;
      final fb = b.fecha ?? 0;
      return fb.compareTo(fa);
    });
    return copia;
  }

  void _irAColectivos(PuntoInteres lugar) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ColectivosY_Rutas(
          destinoInicial: lugar.punto,
          nombreDestino: lugar.nombre,
        ),
      ),
    );
  }

  Future<Resena?> _crearResena(
    PuntoInteres lugar, {
    Resena? existente,
  }) async {
    final nueva = await showModalBottomSheet<Resena>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ResenaModal(lugar: lugar, existente: existente),
    );
    if (nueva == null) return null;
    return Resena(
      usuario: nueva.usuario,
      usuarioId: _currentUserId,
      comentario: nueva.comentario,
      estetica: nueva.estetica,
      atencion: nueva.atencion,
      servicios: nueva.servicios,
      fecha: DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<PuntoInteres?> _guardarResena(
    PuntoInteres lugar,
    Resena resena,
    StateSetter setSheetState,
  ) async {
    final actualizadas = List<Resena>.from(lugar.resenas);

    final index = actualizadas.indexWhere(
      (r) => r.usuarioId.isNotEmpty && r.usuarioId == resena.usuarioId,
    );
    final esEdicion = index >= 0;
    if (esEdicion) {
      actualizadas[index] = resena;
    } else {
      actualizadas.add(resena);
    }

    final lugarActualizado = _clonarLugar(lugar, resenas: actualizadas);
    await _storage.actualizarPunto(lugarActualizado);
    if (!mounted) return lugarActualizado;
    setSheetState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          esEdicion ? '✏️ Tu reseña fue actualizada' : '¡Gracias por tu reseña!',
        ),
      ),
    );
    return lugarActualizado;
  }

  Future<PuntoInteres?> _eliminarResena(
    PuntoInteres lugar,
    Resena resena,
    StateSetter setSheetState,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final surface = _surface(ctx);
        final text = _text(ctx);
        final muted = _muted(ctx);

        return AlertDialog(
          backgroundColor: surface,
          title: Text(
            '¿Eliminar reseña?',
            style: TextStyle(color: text),
          ),
          content: Text(
            'La reseña de "${resena.usuario}" se va a borrar.\n'
            'Esto no se puede deshacer.',
            style: TextStyle(color: muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: TextStyle(color: muted)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return null;

    final actualizadas = lugar.resenas.where((r) => r != resena).toList();
    final lugarActualizado = _clonarLugar(lugar, resenas: actualizadas);
    await _storage.actualizarPunto(lugarActualizado);
    if (!mounted) return lugarActualizado;
    setSheetState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🗑️ Reseña eliminada')),
    );
    return lugarActualizado;
  }

  PuntoInteres _clonarLugar(PuntoInteres l, {List<Resena>? resenas}) {
    return PuntoInteres(
      id: l.id,
      nombre: l.nombre,
      descripcion: l.descripcion,
      lat: l.lat,
      lng: l.lng,
      iconoCode: l.iconoCode,
      colorValue: l.colorValue,
      categoria: l.categoria,
      categoriaLugar: l.categoriaLugar,
      horarios: l.horarios,
      resenas: resenas ?? l.resenas,
      fechaInicio: l.fechaInicio,
      fechaFin: l.fechaFin,
    );
  }

  bool _puedeEliminarResena(Resena r) {
    if (_esAdmin) return true;
    return _esMiResena(r);
  }

  void _mostrarDetalleLugar(PuntoInteres lugar) {
    setState(() => _lugarSeleccionado = lugar);
    _mapKey.currentState?.moverCamara(lugar.punto, 16);

    var lugarLocal = lugar;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.35,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: _surface(ctx),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: _buildDetalleLugar(
              ctx,
              lugarLocal,
              scrollCtrl,
              setSheetState,
              onLugarActualizado: (nuevo) {
                lugarLocal = nuevo;
                setSheetState(() {});
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetalleLugar(
    BuildContext context,
    PuntoInteres lugar,
    ScrollController scrollCtrl,
    StateSetter setSheetState, {
    ValueChanged<PuntoInteres>? onLugarActualizado,
  }) {
    final bg = _bg(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    final abierto = _estaAbierto(lugar);
    final resenasOrd = _resenasOrdenadas(lugar.resenas);
    final puedeResenar = _permiteResenas(lugar.categoriaLugar);
    final categoria = _buscarCategoria(lugar.categoriaLugar);

    return ListView(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: dark ? Colors.white24 : Colors.black12,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.keyboard_arrow_up, size: 12, color: muted),
              const SizedBox(width: 4),
              Text(
                'Deslizá arriba para ampliar · abajo para achicar',
                style: TextStyle(color: muted, fontSize: 10),
              ),
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down, size: 12, color: muted),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(lugar.icono, color: lugar.color, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: abierto
                              ? Colors.green.withValues(alpha: 0.15)
                              : Colors.red.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: abierto ? Colors.green : Colors.red,
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          abierto ? 'ABIERTO' : 'CERRADO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: abierto
                                ? (dark
                                    ? Colors.greenAccent
                                    : Colors.green.shade800)
                                : (dark
                                    ? Colors.redAccent
                                    : Colors.red.shade700),
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (categoria != null)
                        Text(
                          categoria.nombre.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            color: categoria.color,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      else if (lugar.categoriaLugar.isNotEmpty)
                        Text(
                          lugar.categoriaLugar.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            color: muted,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    lugar.nombre,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        if (lugar.resenas.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 20),
              const SizedBox(width: 4),
              Text(
                lugar.puntuacionPromedio.toStringAsFixed(1),
                style: TextStyle(
                  color: text,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '· ${lugar.resenas.length} '
                'reseña${lugar.resenas.length == 1 ? "" : "s"}',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ],

        if (lugar.descripcion.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            lugar.descripcion,
            style: TextStyle(
              color: text,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],

        if (lugar.horarios.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'HORARIOS',
            style: TextStyle(
              fontSize: 11,
              color: muted,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...lugar.horarios.map(
            (h) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.access_time,
                    size: 14,
                    color: muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    h.dia,
                    style: TextStyle(
                      color: text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${h.apertura} - ${h.cierre}',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 20),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _irAColectivos(lugar),
              icon: Icon(
                Icons.directions_bus,
                size: 16,
                color: accent,
              ),
              label: Text(
                'Colectivo',
                style: TextStyle(color: accent, fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accent),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => MapLauncher.showAppChooser(
                context: context,
                lat: lugar.lat,
                lng: lugar.lng,
                nombreLugar: lugar.nombre,
              ),
              icon: const Icon(
                Icons.directions,
                size: 16,
                color: Colors.green,
              ),
              label: const Text(
                'Cómo llegar',
                style: TextStyle(color: Colors.green, fontSize: 12),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.green),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
            if (puedeResenar)
              Builder(
                builder: (_) {
                  Resena? miResena;
                  for (final r in lugar.resenas) {
                    if (_esMiResena(r)) {
                      miResena = r;
                      break;
                    }
                  }
                  final esEdicion = miResena != null;
                  return OutlinedButton.icon(
                    onPressed: () async {
                      final nueva =
                          await _crearResena(lugar, existente: miResena);
                      if (nueva == null) return;
                      final actualizado =
                          await _guardarResena(lugar, nueva, setSheetState);
                      if (actualizado == null) return;
                      onLugarActualizado?.call(actualizado);
                    },
                    icon: Icon(
                      esEdicion ? Icons.edit : Icons.rate_review,
                      size: 16,
                      color: accent,
                    ),
                    label: Text(
                      esEdicion ? 'Editar mi reseña' : 'Dejar reseña',
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: accent),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),

        const SizedBox(height: 20),

        if (puedeResenar) ...[
          Divider(color: border),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'RESEÑAS',
                style: TextStyle(
                  fontSize: 11,
                  color: muted,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${lugar.resenas.length})',
                style: TextStyle(
                  fontSize: 11,
                  color: muted,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lugar.resenas.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    color: muted,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Todavía no hay reseñas. ¡Sé el primero!',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            )
          else
            ...resenasOrd.map(
              (r) => _buildResenaCard(
                context,
                r,
                lugar,
                setSheetState,
                onLugarActualizado: onLugarActualizado,
              ),
            ),
        ] else ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: muted,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Esta categoría (${categoria?.nombre ?? lugar.categoriaLugar}) '
                    'no acepta reseñas.',
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildResenaCard(
    BuildContext context,
    Resena r,
    PuntoInteres lugar,
    StateSetter setSheetState, {
    ValueChanged<PuntoInteres>? onLugarActualizado,
  }) {
    final bg = _bg(context);
    final surface = _surface(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);

    final puedeBorrar = _puedeEliminarResena(r);
    final fechaStr = r.fecha != null ? _formatearFechaResena(r.fecha!) : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: accent.withValues(alpha: 0.15),
                child: Text(
                  r.usuario.isNotEmpty ? r.usuario[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.usuario,
                      style: TextStyle(
                        color: text,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.star,
                          color: Colors.amber,
                          size: 12,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          r.promedio.toStringAsFixed(1),
                          style: TextStyle(
                            color: text,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (fechaStr.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            fechaStr,
                            style: TextStyle(
                              color: muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (puedeBorrar)
                PopupMenuButton<String>(
                  color: surface,
                  icon: Icon(
                    Icons.more_vert,
                    color: muted,
                    size: 18,
                  ),
                  padding: EdgeInsets.zero,
                  onSelected: (v) async {
                    if (v == 'del') {
                      final actualizado =
                          await _eliminarResena(lugar, r, setSheetState);
                      if (actualizado != null) {
                        onLugarActualizado?.call(actualizado);
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'del',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete,
                            color: Colors.redAccent,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Eliminar',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (r.comentario.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              r.comentario,
              style: TextStyle(
                color: text,
                fontSize: 13,
                height: 1.4,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _miniPuntaje(context, 'Estética', r.estetica),
              _miniPuntaje(context, 'Atención', r.atencion),
              _miniPuntaje(context, 'Servicios', r.servicios),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniPuntaje(BuildContext context, String label, double valor) {
    final text = _text(context);
    final muted = _muted(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: TextStyle(color: muted, fontSize: 10),
        ),
        const Icon(Icons.star, color: Colors.amber, size: 10),
        const SizedBox(width: 1),
        Text(
          valor.toStringAsFixed(1),
          style: TextStyle(
            color: text,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  String _formatearFechaResena(int ts) {
    final fecha = DateTime.fromMillisecondsSinceEpoch(ts);
    final ahora = DateTime.now();
    final diff = ahora.difference(fecha);
    if (diff.inDays == 0) return 'Hoy';
    if (diff.inDays == 1) return 'Ayer';
    if (diff.inDays < 7) return 'Hace ${diff.inDays} días';
    return '${fecha.day}/${fecha.month}/${fecha.year}';
  }

  Widget _buildMiniMapa(BuildContext context, {bool maximizado = false}) {
    final surface = _surface(context);
    final text = _text(context);
    final accent = _accent(context);
    final border = _border(context);

    return Container(
      height: maximizado ? null : 220,
      width: double.infinity,
      margin: maximizado
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16),
      decoration: maximizado
          ? null
          : BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
      child: ClipRRect(
        borderRadius:
            maximizado ? BorderRadius.zero : BorderRadius.circular(16),
        child: Stack(
          children: [
            RutaMap(
              key: _mapKey,
              mostrarRutas: false,
              mostrarColectivos: false,
              mostrarEventos: false,
              mostrarLugares: true,
              puntos: _lugarSeleccionado != null
                  ? [_lugarSeleccionado!]
                  : const [],
              rutas: const [],
              modoAgregarPunto: false,
            ),
            if (_lugarSeleccionado == null)
              Positioned(
                top: 10,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Tocá un lugar para verlo en el mapa',
                      style: TextStyle(
                        color: text,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 12,
              right: 12,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: _toggleMapaMaximizado,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: surface,
                      child: Icon(
                        _mapaMaximizado
                            ? Icons.close_fullscreen
                            : Icons.open_in_full,
                        size: 16,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () =>
                        _mapKey.currentState?.centrarEnMiUbicacion(),
                    child: const CircleAvatar(
                      radius: 16,
                      backgroundColor: _primaryViolet,
                      child: Icon(
                        Icons.my_location,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBanner(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final surface = _surface(context);

    return ClipPath(
      clipper: _BannerWaveClipper(),
      child: Container(
        width: double.infinity,
        height: 120 + topPadding,
        color: _primaryViolet,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/lugaresconocer.jpeg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: _primaryViolet,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.landscape,
                  color: Colors.white38,
                  size: 42,
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.black.withValues(alpha: 0.25),
                    Colors.black.withValues(alpha: 0.65),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, topPadding + 10, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Material(
                        color: surface.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _irAlMenu,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _primaryViolet,
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.home,
                              color: _primaryViolet,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Lugares para Conocer',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_lugarSeleccionado != null)
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () =>
                              setState(() => _lugarSeleccionado = null),
                        ),
                    ],
                  ),
                  const Text(
                    'Cine, plazas, compras, restaurantes y más en Jujuy.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBuscador(BuildContext context) {
    final surface = _surface(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: _busquedaCtrl,
        onChanged: (_) => setState(_actualizarListaFiltrada),
        style: TextStyle(color: text, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Buscar lugar...',
          hintStyle: TextStyle(
            color: dark ? Colors.white38 : Colors.black38,
            fontSize: 13,
          ),
          prefixIcon: Icon(Icons.search, color: accent, size: 18),
          suffixIcon: _busquedaCtrl.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: muted, size: 18),
                  onPressed: () {
                    _busquedaCtrl.clear();
                    setState(_actualizarListaFiltrada);
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          fillColor: surface,
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, {required bool maximizado}) {
    final surface = _surface(context);
    final text = _text(context);
    final accent = _accent(context);

    return AppBar(
      leading: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Material(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _irAlMenu,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: accent,
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.home,
                color: accent,
                size: 18,
              ),
            ),
          ),
        ),
      ),
      title: const Text(
        'Lugares para Conocer',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      backgroundColor: maximizado ? surface : Colors.transparent,
      elevation: 0,
      foregroundColor: text,
      actions: [
        if (_lugarSeleccionado != null)
          IconButton(
            icon: Icon(Icons.close, color: text),
            onPressed: () => setState(() => _lugarSeleccionado = null),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _manejarBack,
      child: _mapaMaximizado ? _buildMaximizado(context) : _buildNormal(context),
    );
  }

  Widget _buildMaximizado(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg(context),
      appBar: _buildAppBar(context, maximizado: true),
      body: _buildMiniMapa(context, maximizado: true),
      bottomNavigationBar: _buildBottomNav(context, 3),
    );
  }

  Widget _buildNormal(BuildContext context) {
    final bg = _bg(context);
    final surface = _surface(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    return Scaffold(
      backgroundColor: bg,
      body: Column(
        children: [
          _buildTopBanner(context),
          const SizedBox(height: 8),
          _buildMiniMapa(context),
          const SizedBox(height: 10),
          _buildBuscador(context),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categoriasParaUI.length,
              itemBuilder: (context, index) {
                final cat = _categoriasParaUI[index];
                final isSel = _categoriaSeleccionada == cat.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat.nombre),
                    avatar: Icon(
                      cat.icono,
                      size: 16,
                      color: isSel ? Colors.white : cat.color,
                    ),
                    selected: isSel,
                    selectedColor: _primaryViolet,
                    backgroundColor: surface,
                    side: BorderSide(
                      color: isSel ? accent : border,
                    ),
                    labelStyle: TextStyle(
                      color: isSel ? Colors.white : text,
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                    ),
                    checkmarkColor: Colors.white,
                    onSelected: (_) {
                      setState(() {
                        _categoriaSeleccionada = cat.id;
                        _lugarSeleccionado = null;
                        _actualizarListaFiltrada();
                      });
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'LUGARES DISPONIBLES',
                  style: TextStyle(
                    fontSize: 10,
                    color: muted,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${_lugaresFiltrados.length} encontrados',
                  style: TextStyle(
                    fontSize: 12,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: _lugaresFiltrados.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inbox,
                            size: 40,
                            color: dark ? Colors.white24 : Colors.black26,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _busquedaCtrl.text.trim().isNotEmpty
                                ? 'No hay lugares que coincidan con "${_busquedaCtrl.text.trim()}"'
                                : _categoriasParaUI.isEmpty
                                    ? 'No hay categorías todavía. Creá una desde el panel de admin.'
                                    : 'No hay lugares en esta categoría',
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _lugaresFiltrados.length,
                    itemBuilder: (context, index) =>
                        _buildLugarCard(context, _lugaresFiltrados[index]),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(context, 3),
    );
  }

  Widget _buildLugarCard(BuildContext context, PuntoInteres lugar) {
    final bg = _bg(context);
    final surface = _surface(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    final abierto = _estaAbierto(lugar);
    final tieneResenas = _permiteResenas(lugar.categoriaLugar);
    final categoria = _buscarCategoria(lugar.categoriaLugar);
    final isSelected = _lugarSeleccionado?.id == lugar.id;

    return GestureDetector(
      onTap: () => _mostrarDetalleLugar(lugar),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: dark ? 0.16 : 0.08)
              : surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? accent : border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 52,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(lugar.icono, color: lugar.color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: abierto
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.red.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: abierto ? Colors.green : Colors.red,
                                width: 0.6,
                              ),
                            ),
                            child: Text(
                              abierto ? 'ABIERTO' : 'CERRADO',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: abierto
                                    ? (dark
                                        ? Colors.greenAccent
                                        : Colors.green.shade800)
                                    : (dark
                                        ? Colors.redAccent
                                        : Colors.red.shade700),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (categoria != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: categoria.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: categoria.color.withValues(alpha: 0.5),
                                  width: 0.6,
                                ),
                              ),
                              child: Text(
                                categoria.nombre,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: categoria.color,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        lugar.nombre,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: text,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: dark ? Colors.white38 : Colors.black38,
                ),
              ],
            ),
            if (lugar.descripcion.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                lugar.descripcion,
                style: TextStyle(fontSize: 12, color: muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (tieneResenas && lugar.resenas.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 12),
                  const SizedBox(width: 3),
                  Text(
                    '${lugar.puntuacionPromedio.toStringAsFixed(1)} '
                    '(${lugar.resenas.length})',
                    style: TextStyle(
                      color: text,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context, int currentIndex) {
    final surface = _surface(context);
    final border = _border(context);
    final accent = _accent(context);
    final muted = _muted(context);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(
          top: BorderSide(color: border, width: 0.5),
        ),
      ),
      child: BottomNavigationBar(
        backgroundColor: Colors.transparent,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: accent,
        unselectedItemColor: muted,
        currentIndex: currentIndex,
        onTap: (index) {
          if (index == 0) Navigator.pushReplacementNamed(context, '/menu');
          if (index == 1) {
            Navigator.pushReplacementNamed(context, '/colectivos');
          }
          if (index == 2) Navigator.pushReplacementNamed(context, '/eventos');
        },
        selectedFontSize: 11,
        unselectedFontSize: 11,
        elevation: 0,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Inicio',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.directions_bus_outlined),
            label: 'Colectivos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_outlined),
            label: 'Eventos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.place_outlined),
            label: 'Lugares',
          ),
        ],
      ),
    );
  }
}

class _BannerWaveClipper extends CustomClipper<ui.Path> {
  @override
  ui.Path getClip(Size size) {
    final path = ui.Path();
    path.lineTo(0, size.height - 24);

    path.cubicTo(
      size.width * 0.25,
      size.height + 6,
      size.width * 0.45,
      size.height - 34,
      size.width * 0.70,
      size.height - 14,
    );

    path.cubicTo(
      size.width * 0.85,
      size.height - 2,
      size.width * 0.94,
      size.height - 18,
      size.width,
      size.height - 10,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<ui.Path> oldClipper) => false;
}