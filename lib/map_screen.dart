import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'map_data.dart';
import 'map_storage.dart';
import 'widgets/ruta_map.dart';
import 'widgets/editor_punto.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final GlobalKey<RutaMapState> _mapKey = GlobalKey<RutaMapState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final MapStorage _storage = MapStorage();

  List<PuntoInteres> _puntos = [];
  List<RutaColectivo> _rutas = [];
  List<CategoriaLugar> _categorias = [];
  StreamSubscription? _subPuntos;
  StreamSubscription? _subRutas;
  StreamSubscription? _subCategorias;

  bool _mostrarRutas = false;
  bool _mostrarLugares = false;
  bool _mostrarEventos = false;

  bool _modoAgregarPunto = false;
  bool _modoAgregarRuta = false;
  String? _categoriaForzada;

  bool _panelAbierto = false;
  int _tabActual = 0;

  double _panelHeightFraction = 0.45;
  static const double _panelCloseThreshold = 0.25;
  static const double _panelDefaultFraction = 0.45;
  static const double _panelMaxFraction = 0.9;
  static const List<double> _panelSnapPoints = [0.35, 0.45, 0.65, 0.85, 0.9];

  List<LatLng> _rutaEnProgreso = [];
  List<LatLng> _paradasEnProgreso = [];
  bool _modoEsParada = true;

  String? _puntoSeleccionadoId;
  String? _rutaSeleccionadaId;

  PuntoInteres? get _puntoSeleccionado {
    if (_puntoSeleccionadoId == null) return null;
    for (final p in _puntos) {
      if (p.id == _puntoSeleccionadoId) return p;
    }
    return null;
  }

  RutaColectivo? get _rutaSeleccionada {
    if (_rutaSeleccionadaId == null) return null;
    for (final r in _rutas) {
      if (r.id == _rutaSeleccionadaId) return r;
    }
    return null;
  }

  bool get _haySeleccion =>
      _puntoSeleccionadoId != null || _rutaSeleccionadaId != null;

  List<CategoriaLugar> get _categoriasParaUI =>
      _categorias.isNotEmpty ? _categorias : CategoriasDefault.lista;

  @override
  void initState() {
    super.initState();
    _subPuntos = _storage.streamPuntos().listen((data) {
      if (!mounted) return;
      setState(() {
        _puntos = data;
        if (_puntoSeleccionadoId != null &&
            !data.any((p) => p.id == _puntoSeleccionadoId)) {
          _puntoSeleccionadoId = null;
        }
      });
    });
    _subRutas = _storage.streamRutas().listen((data) {
      if (!mounted) return;
      setState(() {
        _rutas = data;
        if (_rutaSeleccionadaId != null &&
            !data.any((r) => r.id == _rutaSeleccionadaId)) {
          _rutaSeleccionadaId = null;
        }
      });
    });
    _inicializarCategorias();
    _subCategorias = _storage.streamCategorias().listen((data) {
      if (!mounted) return;
      setState(() => _categorias = data);
    });
  }

  Future<void> _inicializarCategorias() async {
    await _storage.inicializarCategoriasDefault();
  }

  @override
  void dispose() {
    _subPuntos?.cancel();
    _subRutas?.cancel();
    _subCategorias?.cancel();
    super.dispose();
  }

  void _abrirPanel({double fraccion = _panelDefaultFraction}) {
    setState(() {
      _panelAbierto = true;
      _panelHeightFraction = fraccion;
    });
  }

  void _cerrarPanel() {
    setState(() {
      _panelAbierto = false;
      _panelHeightFraction = _panelDefaultFraction;
      if (_modoAgregarPunto) {
        _modoAgregarPunto = false;
        _categoriaForzada = null;
      }
      if (_modoAgregarRuta) {
        _modoAgregarRuta = false;
        _rutaEnProgreso.clear();
        _paradasEnProgreso.clear();
      }
    });
  }

  void _onPanelDragUpdate(DragUpdateDetails details) {
    final h = MediaQuery.of(context).size.height;
    setState(() {
      _panelHeightFraction = (_panelHeightFraction - details.delta.dy / h)
          .clamp(0.0, _panelMaxFraction);
    });
  }

  void _onPanelDragEnd(DragEndDetails details) {
    if (_panelHeightFraction < _panelCloseThreshold) {
      _cerrarPanel();
      return;
    }
    var nearest = _panelSnapPoints.first;
    var minDiff = double.infinity;
    for (final point in _panelSnapPoints) {
      final diff = (point - _panelHeightFraction).abs();
      if (diff < minDiff) {
        minDiff = diff;
        nearest = point;
      }
    }
    setState(() => _panelHeightFraction = nearest);
  }

  void _seleccionarPunto(PuntoInteres p) {
    setState(() {
      if (_puntoSeleccionadoId == p.id) {
        _puntoSeleccionadoId = null;
      } else {
        _puntoSeleccionadoId = p.id;
        _rutaSeleccionadaId = null;
      }
    });
    _irAlPunto(p.punto);
  }

  void _seleccionarRuta(RutaColectivo r) {
    setState(() {
      if (_rutaSeleccionadaId == r.id) {
        _rutaSeleccionadaId = null;
      } else {
        _rutaSeleccionadaId = r.id;
        _puntoSeleccionadoId = null;
      }
    });
    if (r.puntosTrazo.isNotEmpty) {
      _irAlPunto(r.puntosTrazo.first);
    }
  }

  void _limpiarSeleccion() {
    setState(() {
      _puntoSeleccionadoId = null;
      _rutaSeleccionadaId = null;
    });
  }

  void _alTocarMapa(LatLng punto) {
    if (_modoAgregarPunto) {
      _confirmarUbicacionPunto(punto);
    }
  }

  void _confirmarUbicacionPunto(LatLng punto) {
    final cat = _categoriaForzada ?? 'lugar';
    setState(() {
      _modoAgregarPunto = false;
      _categoriaForzada = null;
      _panelAbierto = true;
      _panelHeightFraction = _panelDefaultFraction;
    });
    _mostrarFormularioCreacion(punto, categoriaInicial: cat);
  }

  void _irAlPunto(LatLng punto) {
    _mapKey.currentState?.moverCamara(punto, 16);
  }

  void _empezarAgregar(String categoria) {
    setState(() {
      _puntoSeleccionadoId = null;
      _rutaSeleccionadaId = null;
      _modoAgregarPunto = true;
      _modoAgregarRuta = false;
      _categoriaForzada = categoria;
      _panelAbierto = true;
      _panelHeightFraction = 0.40;
    });
  }

  void _empezarAgregarRuta() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            const Text(
              'Crear nueva ruta',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.gps_fixed, color: Colors.teal),
              title: const Text(
                'Trazar ruta manual (mira)',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Apuntá al centro del mapa y agregá puntos',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _puntoSeleccionadoId = null;
                  _rutaSeleccionadaId = null;
                  _modoAgregarRuta = true;
                  _modoAgregarPunto = false;
                  _modoEsParada = true;
                  _panelAbierto = true;
                  _panelHeightFraction = 0.40;
                  _rutaEnProgreso.clear();
                  _paradasEnProgreso.clear();
                });
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.upload_file,
                color: Colors.deepPurpleAccent,
              ),
              title: const Text(
                'Pegar coordenadas',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Pegá las coordenadas una por línea',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _mostrarImportarRuta();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _editarPunto(PuntoInteres p) async {
    setState(() {
      _puntoSeleccionadoId = p.id;
      _rutaSeleccionadaId = null;
    });
    PuntoInteres? editado;
    if (p.categoria == 'evento') {
      editado = await EditorPunto.editarEvento(context, p);
    } else {
      editado = await EditorPunto.editarLugar(
        context,
        p,
        categorias: _categoriasParaUI,
      );
    }
    if (editado == null || !mounted) return;
    await _storage.actualizarPunto(editado);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Punto actualizado')),
    );
  }

  Future<void> _eliminarPunto(PuntoInteres p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        title: const Text('¿Eliminar?', style: TextStyle(color: Colors.white)),
        content: Text(
          'Se va a eliminar "${p.nombre}".\n'
          'Esta acción es irreversible.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final auth = await _pedirPasswordAdmin(
      titulo: 'Confirmar eliminación',
      subtitulo: 'Para eliminar "${p.nombre}" ingresá tu contraseña de admin.',
    );
    if (!auth || !mounted) return;

    await _storage.eliminarPunto(p.id);
    if (!mounted) return;
    if (_puntoSeleccionadoId == p.id) {
      setState(() => _puntoSeleccionadoId = null);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🗑️ Punto eliminado')),
    );
  }

  Future<void> _editarRuta(RutaColectivo r) async {
    setState(() {
      _rutaSeleccionadaId = r.id;
      _puntoSeleccionadoId = null;
    });
    final editada = await _mostrarEditarRuta(r);
    if (editada == null || !mounted) return;
    await _storage.actualizarRuta(editada);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Ruta actualizada')),
    );
  }

  Future<void> _eliminarRuta(RutaColectivo r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        title: const Text(
          '¿Eliminar ruta?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Se va a eliminar "${r.nombre}".\n'
          'Esta acción es irreversible.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final auth = await _pedirPasswordAdmin(
      titulo: 'Confirmar eliminación',
      subtitulo: 'Para eliminar la ruta "${r.nombre}" ingresá tu contraseña.',
    );
    if (!auth || !mounted) return;

    await _storage.eliminarRuta(r.id);
    if (!mounted) return;
    if (_rutaSeleccionadaId == r.id) {
      setState(() => _rutaSeleccionadaId = null);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🗑️ Ruta eliminada')),
    );
  }

  Future<RutaColectivo?> _mostrarEditarRuta(RutaColectivo ruta) {
    return showDialog<RutaColectivo>(
      context: context,
      builder: (_) => _EditarRutaDialog(ruta: ruta),
    );
  }

  Future<void> _mostrarFormularioCreacion(
    LatLng punto, {
    String categoriaInicial = 'lugar',
  }) async {
    final nuevoPunto = await showModalBottomSheet<PuntoInteres>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _FormularioCreacionSheet(
        punto: punto,
        categoriaInicial: categoriaInicial,
        categorias: _categoriasParaUI,
      ),
    );
    if (nuevoPunto == null || !mounted) return;
    await _storage.guardarPunto(nuevoPunto);
    if (!mounted) return;
    setState(() {
      _tabActual = nuevoPunto.categoria == 'evento' ? 0 : 1;
      _panelAbierto = true;
      _panelHeightFraction = _panelDefaultFraction;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Guardado en la nube')),
    );
  }

  Future<void> _mostrarCategoriasSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CategoriasSheet(
        storage: _storage,
        puntos: _puntos,
        pedirPassword: _pedirPasswordAdmin,
      ),
    );
  }

  Future<bool> _pedirPasswordAdmin({
    String? titulo,
    String? subtitulo,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordAdminDialog(
        titulo: titulo,
        subtitulo: subtitulo,
      ),
    );
    return result == true;
  }

  Future<void> _mostrarImportarRuta() async {
    final result = await showModalBottomSheet<(String, String, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _ImportarRutaSheet(),
    );
    if (result == null || !mounted) return;
    _procesarTextoCoordenadas(result.$1, result.$2, result.$3);
  }

  void _procesarTextoCoordenadas(
    String texto,
    String nombreRuta,
    String categoria,
  ) {
    final puntos = <LatLng>[];
    for (final linea in texto.split('\n')) {
      if (!linea.contains(',')) continue;
      final partes = linea.split(',');
      if (partes.length < 2) continue;
      try {
        puntos.add(
          LatLng(
            double.parse(partes[0].trim()),
            double.parse(partes[1].trim()),
          ),
        );
      } catch (_) {}
    }
    if (puntos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay coordenadas válidas')),
      );
      return;
    }
    _mostrarConfiguracionPuntosExtraidos(puntos, nombreRuta, categoria);
  }

  void _mostrarConfiguracionPuntosExtraidos(
    List<LatLng> puntos,
    String nombreRuta,
    String categoria,
  ) {
    final esParadaList = List<bool>.generate(puntos.length, (_) => false);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.8,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Marca las paradas',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Text(
                'Activá el switch solo en las paradas reales',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const Divider(color: Colors.white24),
              Expanded(
                child: ListView.builder(
                  itemCount: puntos.length,
                  itemBuilder: (_, i) => SwitchListTile(
                    title: Text(
                      'Punto ${i + 1}',
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      '${puntos[i].latitude}, ${puntos[i].longitude}',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    activeThumbColor: Colors.greenAccent,
                    activeTrackColor:
                        Colors.greenAccent.withValues(alpha: 0.5),
                    value: esParadaList[i],
                    onChanged: (v) => setS(() => esParadaList[i] = v),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final paradas = <LatLng>[];
                      for (int i = 0; i < puntos.length; i++) {
                        if (esParadaList[i]) paradas.add(puntos[i]);
                      }
                      final nuevaRuta = RutaColectivo(
                        id: '',
                        nombre: nombreRuta,
                        puntosTrazo: puntos,
                        paradas: paradas,
                        colorValue: Colors.deepPurpleAccent.toARGB32(),
                        categoriaRuta: categoria,
                      );
                      await _storage.guardarRuta(nuevaRuta);
                      if (!mounted) return;
                      setState(() {
                        _tabActual = 2;
                        _panelAbierto = true;
                        _panelHeightFraction = _panelDefaultFraction;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('✅ Ruta guardada')),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text(
                      'GUARDAR RUTA',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _agregarPuntoConMira() {
    final centro = _mapKey.currentState?.getCentroActual();
    if (centro == null) return;
    setState(() {
      _rutaEnProgreso.add(centro);
      if (_modoEsParada) _paradasEnProgreso.add(centro);
    });
  }

  void _deshacerUltimoPunto() {
    if (_rutaEnProgreso.isEmpty) return;
    setState(() {
      final u = _rutaEnProgreso.removeLast();
      _paradasEnProgreso.remove(u);
    });
  }

  Future<void> _guardarRutaEnProgreso() async {
    if (_rutaEnProgreso.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agregá al menos 2 puntos')),
      );
      return;
    }
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _GuardarRutaEnProgresoDialog(),
    );
    if (result == null || result.$1.isEmpty || !mounted) return;
    final nueva = RutaColectivo(
      id: '',
      nombre: result.$1,
      puntosTrazo: List.from(_rutaEnProgreso),
      paradas: List.from(_paradasEnProgreso),
      colorValue: Colors.deepPurpleAccent.toARGB32(),
      categoriaRuta: result.$2,
    );
    await _storage.guardarRuta(nueva);
    if (!mounted) return;
    setState(() {
      _rutaEnProgreso.clear();
      _paradasEnProgreso.clear();
      _modoAgregarRuta = false;
      _tabActual = 2;
      _panelAbierto = true;
      _panelHeightFraction = _panelDefaultFraction;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✅ Ruta "${result.$1}" guardada')),
    );
  }

  void _cancelarRuta() {
    setState(() {
      _rutaEnProgreso.clear();
      _paradasEnProgreso.clear();
      _modoAgregarRuta = false;
      _panelAbierto = true;
      _panelHeightFraction = _panelDefaultFraction;
    });
  }

  // ═══════════════════════════════════════════════════════════════
  // DRAWER (menú hamburguesa)
  // ═══════════════════════════════════════════════════════════════
  Widget _buildDrawer() {
    final puntoSel = _puntoSeleccionado;
    final rutaSel = _rutaSeleccionada;
    return Drawer(
      backgroundColor: const Color(0xFF161925),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF7F6C).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.map,
                      color: Color(0xFFFF7F6C),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mapa',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Filtros y opciones',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 1),

            // Sección filtros
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'FILTROS',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),

            if (_haySeleccion)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7F6C).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Color(0xFFFF7F6C),
                        size: 16,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Los filtros no se aplican mientras hay una selección activa',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            _drawerFilterToggle(
              'Rutas',
              Icons.alt_route,
              Colors.amber,
              _mostrarRutas,
              (v) => setState(() => _mostrarRutas = v),
            ),
            _drawerFilterToggle(
              'Lugares',
              Icons.place,
              Colors.blueAccent,
              _mostrarLugares,
              (v) => setState(() => _mostrarLugares = v),
            ),
            _drawerFilterToggle(
              'Eventos',
              Icons.event,
              Colors.pinkAccent,
              _mostrarEventos,
              (v) => setState(() => _mostrarEventos = v),
            ),

            const Spacer(),
            const Divider(color: Colors.white10, height: 1),

            // Menú principal
            ListTile(
              leading: const Icon(
                Icons.home,
                color: Color(0xFFFF7F6C),
                size: 22,
              ),
              title: const Text(
                'Menú principal',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushReplacementNamed(context, '/menu');
              },
            ),

            // Salir
            ListTile(
              leading: const Icon(
                Icons.logout,
                color: Color(0xFFFF7F6C),
                size: 22,
              ),
              title: const Text(
                'Cerrar sesión',
                style: TextStyle(
                  color: Color(0xFFFF7F6C),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              onTap: () async {
                Navigator.pop(context);
                await FirebaseAuth.instance.signOut();
                if (!mounted) return;
                Navigator.pushReplacementNamed(context, '/login');
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _drawerFilterToggle(
    String label,
    IconData icon,
    Color color,
    bool value,
    void Function(bool) onChanged,
  ) {
    return SwitchListTile(
      secondary: Icon(icon, color: color, size: 22),
      title: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      value: value,
      activeThumbColor: color,
      activeTrackColor: color.withValues(alpha: 0.5),
      onChanged: onChanged,
      dense: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final systemBottom = MediaQuery.of(context).viewPadding.bottom;
    final panelHeight = _panelAbierto ? h * _panelHeightFraction : 0.0;
    final miniBarHeight = 90.0 + systemBottom;

    final puntoSel = _puntoSeleccionado;
    final rutaSel = _rutaSeleccionada;
    final haySeleccion = _haySeleccion;

    final List<PuntoInteres> puntosAMostrar = haySeleccion
        ? (puntoSel != null ? [puntoSel] : <PuntoInteres>[])
        : _puntos;
    final List<RutaColectivo> rutasAMostrar = haySeleccion
        ? (rutaSel != null ? [rutaSel] : <RutaColectivo>[])
        : _rutas;

    final bool flagMostrarLugares = haySeleccion
        ? puntoSel?.categoria == 'lugar'
        : _mostrarLugares;
    final bool flagMostrarEventos = haySeleccion
        ? puntoSel?.categoria == 'evento'
        : _mostrarEventos;
    final bool flagMostrarRutas =
        haySeleccion ? rutaSel != null : _mostrarRutas;

    return Scaffold(
      key: _scaffoldKey,
      extendBodyBehindAppBar: true,
      drawer: _buildDrawer(),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          tooltip: 'Menú',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(
          'Mapa',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: RutaMap(
              key: _mapKey,
              mostrarRutas: flagMostrarRutas,
              mostrarLugares: flagMostrarLugares,
              mostrarEventos: flagMostrarEventos,
              mostrarColectivos: false,
              puntos: puntosAMostrar,
              rutas: rutasAMostrar,
              modoAgregarPunto: _modoAgregarPunto,
              modoAgregarRuta: false,
              rutaEnProgreso: _rutaEnProgreso,
              paradasEnProgreso: _paradasEnProgreso,
              onMapTap: _alTocarMapa,
              idPuntoDestacado: _puntoSeleccionadoId,
              idRutaDestacada: _rutaSeleccionadaId,
              mostrarNumerosParadas: rutaSel != null,
            ),
          ),

          // Chip de selección activa (solo cuando hay una)
          if (haySeleccion)
            Positioned(
              top: MediaQuery.of(context).padding.top + kToolbarHeight + 8,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Flexible(
                    child: InputChip(
                      avatar: const Icon(
                        Icons.filter_center_focus,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        puntoSel?.nombre ??
                            rutaSel?.nombre ??
                            'Seleccionado',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      backgroundColor: const Color(0xFFFF7F6C),
                      deleteIcon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.white,
                      ),
                      onDeleted: _limpiarSeleccion,
                      onPressed: _limpiarSeleccion,
                    ),
                  ),
                ],
              ),
            ),

          if (_modoAgregarRuta || _modoAgregarPunto)
            Positioned.fill(
              child: IgnorePointer(
                child: Stack(
                  children: [
                    const Center(
                      child: Icon(
                        Icons.add,
                        size: 44,
                        color: Colors.blueAccent,
                        shadows: [
                          Shadow(color: Colors.black45, blurRadius: 6),
                          Shadow(color: Colors.white, blurRadius: 2),
                        ],
                      ),
                    ),
                    Align(
                      alignment: const Alignment(0, 0.15),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _modoAgregarRuta
                              ? 'Apunta y confirma'
                              : 'Ubicá el ${_categoriaForzada ?? "punto"}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          Positioned(
            right: 16,
            bottom: _panelAbierto ? panelHeight + 16 : miniBarHeight + 16,
            child: FloatingActionButton(
              heroTag: 'mi_ubicacion',
              backgroundColor: const Color(0xFF161925),
              foregroundColor: const Color(0xFFFF7F6C),
              onPressed: () => _mapKey.currentState?.centrarEnMiUbicacion(),
              child: const Icon(Icons.my_location),
            ),
          ),

          if (!_panelAbierto && !_modoAgregarRuta && !_modoAgregarPunto)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: GestureDetector(
                onTap: _abrirPanel,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF161925),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(color: Colors.black54, blurRadius: 12),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    bottom: true,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 44,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.keyboard_arrow_up,
                                color: Colors.white70,
                                size: 22,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Abrir panel de gestión',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Eventos · Lugares · Rutas',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          if (_panelAbierto)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: panelHeight,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF161925),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  boxShadow: [
                    BoxShadow(color: Colors.black54, blurRadius: 12),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  bottom: true,
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _cerrarPanel,
                        onVerticalDragUpdate: _onPanelDragUpdate,
                        onVerticalDragEnd: _onPanelDragEnd,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Icon(
                                Icons.keyboard_arrow_down,
                                color: Colors.white38,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: _modoAgregarRuta
                            ? SingleChildScrollView(
                                child: _buildPanelTrazarRuta(),
                              )
                            : _modoAgregarPunto
                                ? SingleChildScrollView(
                                    child: _buildPanelAgregarPunto(),
                                  )
                                : _buildPanelTabs(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPanelTabs() {
    return DefaultTabController(
      length: 3,
      initialIndex: _tabActual,
      child: Column(
        children: [
          TabBar(
            onTap: (i) => setState(() => _tabActual = i),
            labelColor: const Color(0xFFFF7F6C),
            unselectedLabelColor: Colors.white54,
            indicatorColor: const Color(0xFFFF7F6C),
            tabs: const [
              Tab(text: 'Eventos'),
              Tab(text: 'Lugares'),
              Tab(text: 'Rutas'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildTabEventos(),
                _buildTabLugares(),
                _buildTabRutas(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabEventos() {
    final eventos = _puntos.where((p) => p.categoria == 'evento').toList();
    return _tabLayout(
      ayuda:
          '📍 Estos son los eventos del mapa. Tocá uno para verlo centrado, ✏️ para editar o 🗑️ para eliminar.',
      items: eventos,
      empty: 'Todavía no hay eventos creados',
      itemBuilder: (p) => _itemPunto(p),
      textoBoton: 'Crear nuevo evento',
      colorBoton: Colors.pinkAccent,
      onCrear: () => _empezarAgregar('evento'),
    );
  }

  Widget _buildTabLugares() {
    final lugares = _puntos.where((p) => p.categoria == 'lugar').toList();
    return _tabLayout(
      ayuda:
          '📍 Estos son los lugares del mapa. Tocá uno para verlo centrado, ✏️ para editar o 🗑️ para eliminar.',
      items: lugares,
      empty: 'Todavía no hay lugares creados',
      itemBuilder: (p) => _itemPunto(p),
      textoBoton: 'Crear nuevo lugar',
      colorBoton: Colors.blueAccent,
      onCrear: () => _empezarAgregar('lugar'),
      headerExtra: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _mostrarCategoriasSheet,
            icon: const Icon(Icons.category_outlined, size: 18),
            label: Text(
              'Gestionar categorías (${_categoriasParaUI.length})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFFF7F6C),
              side: const BorderSide(color: Color(0xFFFF7F6C)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabRutas() {
    return _tabLayout(
      ayuda:
          '🚌 Estas son las líneas del mapa. Tocá una para verla centrada, ✏️ para editar o 🗑️ para eliminar.',
      items: _rutas,
      empty: 'Todavía no hay rutas creadas',
      itemBuilder: (r) => _itemRuta(r),
      textoBoton: 'Crear nueva ruta',
      colorBoton: Colors.teal,
      onCrear: _empezarAgregarRuta,
    );
  }

  Widget _tabLayout<T>({
    required String ayuda,
    required List<T> items,
    required String empty,
    required Widget Function(T) itemBuilder,
    required String textoBoton,
    required Color colorBoton,
    required VoidCallback onCrear,
    Widget? headerExtra,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2235),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  color: Color(0xFFFF7F6C),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ayuda,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (headerExtra != null) headerExtra,
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.inbox,
                          size: 40,
                          color: Colors.white24,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          empty,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: items.length,
                  itemBuilder: (_, i) => itemBuilder(items[i]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: SizedBox(
            width: double.infinity,
            height: 62,
            child: ElevatedButton.icon(
              onPressed: onCrear,
              icon: const Icon(Icons.add, size: 22),
              label: Text(
                textoBoton,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorBoton,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemPunto(PuntoInteres p) {
    final esSeleccionado = _puntoSeleccionadoId == p.id;
    final subtitulo = p.categoria == 'evento'
        ? (p.fechaInicio != null ? _formatearFecha(p.fechaInicio!) : 'Sin fecha')
        : p.categoriaLugar;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: esSeleccionado
            ? const Color(0xFF2E334D)
            : const Color(0xFF1E2235),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esSeleccionado ? const Color(0xFFFF7F6C) : Colors.white10,
          width: esSeleccionado ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 4,
        ),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF2E334D),
          child: Icon(p.icono, color: p.color, size: 20),
        ),
        title: Text(
          p.nombre,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          subtitulo,
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(
                Icons.edit,
                color: Colors.amberAccent,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _editarPunto(p),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(
                Icons.delete,
                color: Colors.redAccent,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _eliminarPunto(p),
            ),
          ],
        ),
        onTap: () => _seleccionarPunto(p),
      ),
    );
  }

  Widget _itemRuta(RutaColectivo r) {
    final esSeleccionado = _rutaSeleccionadaId == r.id;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: esSeleccionado
            ? const Color(0xFF2E334D)
            : const Color(0xFF1E2235),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esSeleccionado ? const Color(0xFFFF7F6C) : Colors.white10,
          width: esSeleccionado ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 4,
        ),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF2E334D),
          child: Icon(Icons.alt_route, color: r.color, size: 20),
        ),
        title: Text(
          r.nombre,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${r.empresa.isNotEmpty ? "${r.empresa} · " : ""}'
          '${r.categoriaRuta == 'santa_ana' ? "Santa Ana" : "Urbano"}',
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(
                Icons.edit,
                color: Colors.amberAccent,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _editarRuta(r),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(
                Icons.delete,
                color: Colors.redAccent,
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _eliminarRuta(r),
            ),
          ],
        ),
        onTap: () => _seleccionarRuta(r),
      ),
    );
  }

  String _formatearFecha(int ts) {
    final fecha = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${fecha.day}/${fecha.month}/${fecha.year} · '
        '${fecha.hour.toString().padLeft(2, '0')}:'
        '${fecha.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildPanelAgregarPunto() {
    final cat = _categoriaForzada ?? 'lugar';
    final esEvento = cat == 'evento';
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                esEvento ? Icons.event : Icons.place,
                color: esEvento ? Colors.pinkAccent : Colors.blueAccent,
                size: 22,
              ),
              const SizedBox(width: 10),
              Text(
                'Ubicando nuevo ${esEvento ? "evento" : "lugar"}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Movés el mapa hasta que el + quede sobre el lugar exacto, y tocás Confirmar.',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: () {
                final centro = _mapKey.currentState?.getCentroActual();
                if (centro == null) return;
                _confirmarUbicacionPunto(centro);
              },
              icon: const Icon(Icons.check_circle),
              label: const Text(
                'CONFIRMAR UBICACIÓN',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    esEvento ? Colors.pinkAccent : Colors.blueAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => setState(() {
                _modoAgregarPunto = false;
                _categoriaForzada = null;
                _panelAbierto = true;
                _panelHeightFraction = _panelDefaultFraction;
              }),
              icon: const Icon(Icons.cancel, size: 18),
              label: const Text('Cancelar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey[800],
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelTrazarRuta() {
    final numParadas = _paradasEnProgreso.length;
    final Color colorParadas = numParadas >= 2
        ? const Color(0xFF00E676)
        : Colors.redAccent;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.gps_fixed, color: Colors.teal, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Trazando ruta',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2235),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${_rutaEnProgreso.length}',
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const TextSpan(
                        text: ' pts · ',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                      TextSpan(
                        text: '$numParadas',
                        style: TextStyle(
                          color: colorParadas,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const TextSpan(
                        text: ' paradas',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.undo, color: Colors.white),
                tooltip: 'Deshacer',
                onPressed: _deshacerUltimoPunto,
              ),
            ],
          ),
          SwitchListTile(
            title: const Text(
              'Próximo punto es PARADA',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            subtitle: const Text(
              'Apagalo si es solo una curva',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            activeThumbColor: Colors.greenAccent,
            activeTrackColor: Colors.greenAccent.withValues(alpha: 0.5),
            value: _modoEsParada,
            onChanged: (v) => setState(() => _modoEsParada = v),
            contentPadding: EdgeInsets.zero,
          ),
          if (numParadas < 2)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                '⚠️ Necesitás al menos 2 paradas para que la ruta sirva',
                style: TextStyle(
                  color: Colors.redAccent.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _agregarPuntoConMira,
              icon: const Icon(Icons.gps_fixed),
              label: const Text(
                'AGREGAR PUNTO EN LA MIRA',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _guardarRutaEnProgreso,
                  icon: const Icon(Icons.save, size: 18),
                  label: const Text('Guardar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _cancelarRuta,
                  icon: const Icon(Icons.cancel, size: 18),
                  label: const Text('Cancelar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SHEET DE CATEGORÍAS
// ═══════════════════════════════════════════════════════════════
class _CategoriasSheet extends StatefulWidget {
  final MapStorage storage;
  final List<PuntoInteres> puntos;
  final Future<bool> Function({String? titulo, String? subtitulo})
      pedirPassword;

  const _CategoriasSheet({
    required this.storage,
    required this.puntos,
    required this.pedirPassword,
  });

  @override
  State<_CategoriasSheet> createState() => _CategoriasSheetState();
}

class _CategoriasSheetState extends State<_CategoriasSheet> {
  List<CategoriaLugar> _categorias = [];
  StreamSubscription? _sub;

  List<CategoriaLugar> get _categoriasParaUI =>
      _categorias.isNotEmpty ? _categorias : CategoriasDefault.lista;

  @override
  void initState() {
    super.initState();
    widget.storage.inicializarCategoriasDefault();
    _sub = widget.storage.streamCategorias().listen(
      (data) {
        if (!mounted) return;
        setState(() => _categorias = data);
      },
      onError: (e) {
        debugPrint('Error streamCategorias en sheet: $e');
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _crearCategoria() async {
    final nueva = await showModalBottomSheet<CategoriaLugar>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _FormularioCrearCategoriaSheet(
        storage: widget.storage,
        slugsExistentes: _categorias.map((c) => c.id).toSet(),
      ),
    );
    if (nueva == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✅ Categoría "${nueva.nombre}" creada')),
    );
  }

  Future<void> _toggleResenasCategoria(CategoriaLugar cat) async {
    final actualizada = cat.copyWith(permiteResenas: !cat.permiteResenas);
    final ok = await widget.storage.actualizarCategoria(actualizada);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ No se pudo actualizar la categoría')),
      );
    }
  }

  Future<void> _eliminarCategoria(CategoriaLugar cat) async {
    if (_categoriasParaUI.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No podés eliminar la última categoría.'),
        ),
      );
      return;
    }

    final lugares = widget.puntos
        .where((p) => p.categoria == 'lugar' && p.categoriaLugar == cat.id)
        .toList();
    final numLugares = lugares.length;
    final numResenas =
        lugares.fold<int>(0, (sum, l) => sum + l.resenas.length);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        title: Text(
          '¿Eliminar categoría "${cat.nombre}"?',
          style: const TextStyle(color: Colors.white),
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '⚠️ Esta acción es IRREVERSIBLE.',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              numLugares > 0
                  ? 'Se van a eliminar $numLugares '
                    'lugar${numLugares == 1 ? "" : "es"} '
                    'y $numResenas reseña${numResenas == 1 ? "" : "s"} asociadas.'
                  : 'No hay lugares asociados a esta categoría.',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final auth = await widget.pedirPassword(
      titulo: 'Confirmar eliminación',
      subtitulo: 'Para eliminar "${cat.nombre}" y sus $numLugares lugares, '
          'ingresá tu contraseña de admin.',
    );
    if (!auth || !mounted) return;

    final resultado =
        await widget.storage.eliminarCategoriaConCascada(cat.id);
    if (!mounted) return;

    if (resultado) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '🗑️ Categoría "${cat.nombre}" eliminada ($numLugares lugares)',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ No se pudo eliminar la categoría')),
      );
    }
  }

  Future<void> _restaurarCategoriasDefault() async {
    final ok = await widget.storage.restaurarCategoriasDefault();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '✅ Categorías default restauradas'
              : '❌ No se pudieron restaurar',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.category_outlined,
                    color: Color(0xFFFF7F6C),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Categorías de lugares',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2235),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Color(0xFFFF7F6C),
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '🏷️ Podés activar o desactivar las reseñas en cada categoría. '
                        'Eliminar una categoría borra también todos sus lugares y reseñas. '
                        'Los lugares de las otras categorías no se tocan.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(color: Colors.white10, height: 1),
            Expanded(
              child: _categorias.isEmpty
                  ? const Center(
                      child: Text(
                        'Cargando categorías...',
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      itemCount: _categorias.length,
                      itemBuilder: (_, i) => _itemCategoria(_categorias[i]),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: _crearCategoria,
                        icon: const Icon(Icons.add, size: 22),
                        label: const Text(
                          'Crear nueva categoría',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF7F6C),
                          foregroundColor: const Color(0xFF131622),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 56,
                    width: 56,
                    child: ElevatedButton(
                      onPressed: _restaurarCategoriasDefault,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E2235),
                        foregroundColor: Colors.white70,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Icon(Icons.restore, size: 22),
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

  Widget _itemCategoria(CategoriaLugar cat) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2235),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: cat.color.withValues(alpha: 0.2),
                  child: Icon(cat.icono, color: cat.color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.nombre,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (cat.descripcion.isNotEmpty)
                        Text(
                          cat.descripcion,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (cat.esDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      'default',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  tooltip: 'Eliminar categoría',
                  onPressed: () => _eliminarCategoria(cat),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text(
              'Permitir reseñas',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            value: cat.permiteResenas,
            activeThumbColor: Colors.greenAccent,
            activeTrackColor: Colors.greenAccent.withValues(alpha: 0.5),
            onChanged: (_) => _toggleResenasCategoria(cat),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            dense: true,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// DIÁLOGOS Y SHEETS
// ═══════════════════════════════════════════════════════════════
class _EditarRutaDialog extends StatefulWidget {
  final RutaColectivo ruta;
  const _EditarRutaDialog({required this.ruta});

  @override
  State<_EditarRutaDialog> createState() => _EditarRutaDialogState();
}

class _EditarRutaDialogState extends State<_EditarRutaDialog> {
  static const _colores = <int>[
    0xFFC51414,
    0xFFF0F343,
    0xFF00C853,
    0xFF2979FF,
    0xFF9C27B0,
    0xFFFF7F6C,
    0xFFFFFFFF,
  ];

  late final TextEditingController _nombreCtrl;
  late final TextEditingController _empresaCtrl;
  late String _categoria;
  late int _colorValue;
  late int _inicioIdx;
  late int _retornoIdx;

  int get _totalParadas => widget.ruta.paradas.length;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.ruta.nombre);
    _empresaCtrl = TextEditingController(text: widget.ruta.empresa);
    _categoria = widget.ruta.categoriaRuta;
    _colorValue = widget.ruta.colorValue;
    _inicioIdx = widget.ruta.indiceInicio ?? -1;
    _retornoIdx = widget.ruta.indiceRetorno ?? -1;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _empresaCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final n = _nombreCtrl.text.trim();
    if (n.isEmpty) return;

    if (_inicioIdx >= 0 && _retornoIdx >= 0 && _inicioIdx >= _retornoIdx) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El inicio debe ser una parada anterior al retorno'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    Navigator.pop(
      context,
      widget.ruta.copyWith(
        nombre: n,
        empresa: _empresaCtrl.text.trim(),
        categoriaRuta: _categoria,
        colorValue: _colorValue,
        indiceInicio: _inicioIdx < 0 ? null : _inicioIdx,
        indiceRetorno: _retornoIdx < 0 ? null : _retornoIdx,
        clearIndiceInicio: _inicioIdx < 0,
        clearIndiceRetorno: _retornoIdx < 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E2235),
      title: const Text(
        'Editar ruta',
        style: TextStyle(color: Colors.white),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nombre de la línea',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _empresaCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Empresa (opcional)',
                hintStyle: TextStyle(color: Colors.white24),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _categoria,
              dropdownColor: const Color(0xFF161925),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Pestaña (categoría)',
              ),
              items: const [
                DropdownMenuItem(value: 'urbano', child: Text('Urbano')),
                DropdownMenuItem(value: 'santa_ana', child: Text('Santa Ana')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _categoria = v);
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Color del trazo',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _colores.map((c) {
                final sel = c == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = c),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? Colors.white : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF161925),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.alt_route,
                        color: Color(0xFFFF7F6C),
                        size: 18,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Recorrido',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Marcá qué parada es el inicio y en cuál empieza la vuelta. '
                    'Los números en el mapa coinciden con estas paradas.',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _inicioIdx,
                    dropdownColor: const Color(0xFF161925),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Parada de INICIO',
                      labelStyle: TextStyle(
                        color: Color(0xFFFF7F6C),
                        fontSize: 12,
                      ),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: -1,
                        child: Text(
                          'Automático (parada 1)',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      ...List.generate(_totalParadas, (i) {
                        final p = widget.ruta.paradas[i];
                        return DropdownMenuItem(
                          value: i,
                          child: Text(
                            'Parada ${i + 1} · '
                            '${p.latitude.toStringAsFixed(4)}, '
                            '${p.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      }),
                    ],
                    onChanged: (v) =>
                        setState(() => _inicioIdx = v ?? -1),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _retornoIdx,
                    dropdownColor: const Color(0xFF161925),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText:
                          'Parada de RETORNO (fin ida / inicio vuelta)',
                      labelStyle: TextStyle(
                        color: Color(0xFFFF7F6C),
                        fontSize: 12,
                      ),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: -1,
                        child: Text(
                          'Sin retorno (solo ida)',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      ...List.generate(_totalParadas, (i) {
                        final p = widget.ruta.paradas[i];
                        return DropdownMenuItem(
                          value: i,
                          child: Text(
                            'Parada ${i + 1} · '
                            '${p.latitude.toStringAsFixed(4)}, '
                            '${p.longitude.toStringAsFixed(4)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      }),
                    ],
                    onChanged: (v) =>
                        setState(() => _retornoIdx = v ?? -1),
                  ),
                  if (_inicioIdx >= 0 &&
                      _retornoIdx >= 0 &&
                      _inicioIdx >= _retornoIdx)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        '⚠️ El inicio debe ser una parada anterior al retorno',
                        style: TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Trazo: ${widget.ruta.puntosTrazo.length} pts · '
              'Paradas: ${widget.ruta.paradas.length}',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _FormularioCreacionSheet extends StatefulWidget {
  final LatLng punto;
  final String categoriaInicial;
  final List<CategoriaLugar> categorias;

  const _FormularioCreacionSheet({
    required this.punto,
    required this.categoriaInicial,
    required this.categorias,
  });

  @override
  State<_FormularioCreacionSheet> createState() =>
      _FormularioCreacionSheetState();
}

class _FormularioCreacionSheetState extends State<_FormularioCreacionSheet> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _descCtrl;
  late String _categoriaPrincipal;
  late String _subcategoriaLugar;
  final List<HorarioAtencion> _horariosTemporales = [];
  DateTime? _fechaInicioEvento;
  DateTime? _fechaFinEvento;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _categoriaPrincipal = widget.categoriaInicial;
    if (widget.categorias.isNotEmpty) {
      final existeDefault = widget.categorias.any((c) => c.id == 'gastronomia');
      _subcategoriaLugar = existeDefault
          ? 'gastronomia'
          : widget.categorias.first.id;
    } else {
      _subcategoriaLugar = 'gastronomia';
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _agregarHorarioAlSheet() async {
    final h = await _mostrarAgregarHorarioDialog(context);
    if (h == null || !mounted) return;
    setState(() => _horariosTemporales.add(h));
  }

  Future<void> _elegirFecha({required bool esInicio}) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;
    final fecha = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (esInicio) {
        _fechaInicioEvento = fecha;
      } else {
        _fechaFinEvento = fecha;
      }
    });
  }

  void _guardar() {
    if (_nombreCtrl.text.isEmpty) return;
    final iconoFinal = _categoriaPrincipal == 'evento'
        ? Icons.event
        : Icons.place;
    final colorFinal = _categoriaPrincipal == 'evento'
        ? Colors.pinkAccent
        : Colors.blueAccent;
    final nuevoPunto = PuntoInteres(
      id: '',
      nombre: _nombreCtrl.text.trim(),
      descripcion: _descCtrl.text.trim(),
      lat: widget.punto.latitude,
      lng: widget.punto.longitude,
      iconoCode: iconoFinal.codePoint,
      colorValue: colorFinal.toARGB32(),
      categoria: _categoriaPrincipal,
      categoriaLugar:
          _categoriaPrincipal == 'lugar' ? _subcategoriaLugar : '',
      horarios: _horariosTemporales,
      fechaInicio: _fechaInicioEvento?.millisecondsSinceEpoch,
      fechaFin: _fechaFinEvento?.millisecondsSinceEpoch,
    );
    Navigator.pop(context, nuevoPunto);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  _categoriaPrincipal == 'evento'
                      ? 'Nuevo Evento'
                      : 'Nuevo Lugar',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Descripción breve',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              initialValue: _categoriaPrincipal,
              dropdownColor: const Color(0xFF1E2235),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: const [
                DropdownMenuItem(value: 'lugar', child: Text('Lugar')),
                DropdownMenuItem(value: 'evento', child: Text('Evento')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _categoriaPrincipal = v);
              },
            ),
            if (_categoriaPrincipal == 'lugar') ...[
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: _subcategoriaLugar,
                dropdownColor: const Color(0xFF1E2235),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Categoría de lugar',
                ),
                items: widget.categorias
                    .map(
                      (cat) => DropdownMenuItem<String>(
                        value: cat.id,
                        child: Row(
                          children: [
                            Icon(cat.icono, color: cat.color, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cat.nombre,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _subcategoriaLugar = v);
                },
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Horarios',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _agregarHorarioAlSheet,
                    icon: const Icon(
                      Icons.add,
                      color: Color(0xFFFF7F6C),
                      size: 18,
                    ),
                    label: const Text(
                      'Agregar',
                      style: TextStyle(color: Color(0xFFFF7F6C)),
                    ),
                  ),
                ],
              ),
              if (_horariosTemporales.isEmpty)
                const Text(
                  'Sin horarios cargados.',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ..._horariosTemporales.map(
                (h) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(
                    Icons.access_time,
                    color: Colors.white54,
                    size: 18,
                  ),
                  title: Text(
                    '${h.dia}: ${h.apertura} - ${h.cierre}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                    onPressed: () => setState(
                      () => _horariosTemporales.remove(h),
                    ),
                  ),
                ),
              ),
            ],
            if (_categoriaPrincipal == 'evento') ...[
              const SizedBox(height: 20),
              const Text(
                'Fechas',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _elegirFecha(esInicio: true),
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        _fechaInicioEvento == null
                            ? 'Inicio'
                            : '${_fechaInicioEvento!.day}/'
                                '${_fechaInicioEvento!.month} '
                                '${_fechaInicioEvento!.hour}:'
                                '${_fechaInicioEvento!.minute.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E334D),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _elegirFecha(esInicio: false),
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        _fechaFinEvento == null
                            ? 'Fin'
                            : '${_fechaFinEvento!.day}/'
                                '${_fechaFinEvento!.month} '
                                '${_fechaFinEvento!.hour}:'
                                '${_fechaFinEvento!.minute.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E334D),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _guardar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF7F6C),
                  foregroundColor: const Color(0xFF131622),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'GUARDAR',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

Future<HorarioAtencion?> _mostrarAgregarHorarioDialog(
  BuildContext context,
) async {
  var diaSeleccionado = 'Lunes';
  TimeOfDay? horaApertura, horaCierre;
  return showDialog<HorarioAtencion>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        backgroundColor: const Color(0xFF1E2235),
        title: const Text(
          'Nuevo Horario',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: diaSeleccionado,
              dropdownColor: const Color(0xFF161925),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Día'),
              items: const [
                'Lunes',
                'Martes',
                'Miércoles',
                'Jueves',
                'Viernes',
                'Sábado',
                'Domingo',
              ]
                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                setS(() => diaSeleccionado = v);
              },
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: const TimeOfDay(hour: 8, minute: 0),
                      );
                      if (t != null) setS(() => horaApertura = t);
                    },
                    child: Text(
                      horaApertura == null
                          ? 'Apertura'
                          : 'Abre: ${horaApertura!.format(ctx)}',
                      style: const TextStyle(color: Colors.greenAccent),
                    ),
                  ),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: const TimeOfDay(hour: 20, minute: 0),
                      );
                      if (t != null) setS(() => horaCierre = t);
                    },
                    child: Text(
                      horaCierre == null
                          ? 'Cierre'
                          : 'Cierra: ${horaCierre!.format(ctx)}',
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              if (horaApertura != null && horaCierre != null) {
                Navigator.pop(
                  ctx,
                  HorarioAtencion(
                    dia: diaSeleccionado,
                    apertura: horaApertura!.format(ctx),
                    cierre: horaCierre!.format(ctx),
                  ),
                );
              }
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    ),
  );
}

class _ImportarRutaSheet extends StatefulWidget {
  const _ImportarRutaSheet();

  @override
  State<_ImportarRutaSheet> createState() => _ImportarRutaSheetState();
}

class _ImportarRutaSheetState extends State<_ImportarRutaSheet> {
  late final TextEditingController _textoCtrl;
  late final TextEditingController _nombreCtrl;
  String _categoriaRuta = 'urbano';

  @override
  void initState() {
    super.initState();
    _textoCtrl = TextEditingController();
    _nombreCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _textoCtrl.dispose();
    _nombreCtrl.dispose();
    super.dispose();
  }

  void _procesar() {
    if (_textoCtrl.text.isEmpty || _nombreCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completá nombre y coordenadas')),
      );
      return;
    }
    Navigator.pop(
      context,
      (_textoCtrl.text, _nombreCtrl.text, _categoriaRuta),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Importar ruta desde texto',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Coordenadas (una por línea: lat, lng)',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _textoCtrl,
              maxLines: 5,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: const InputDecoration(
                hintText: '-24.1858, -65.2995\n...',
                hintStyle: TextStyle(color: Colors.white24),
                border: OutlineInputBorder(),
                fillColor: Color(0xFF1E2235),
                filled: true,
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nombre de la línea',
              ),
            ),
            const SizedBox(height: 15),
            DropdownButtonFormField<String>(
              initialValue: _categoriaRuta,
              dropdownColor: const Color(0xFF1E2235),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Empresa'),
              items: const [
                DropdownMenuItem(value: 'urbano', child: Text('Urbano')),
                DropdownMenuItem(value: 'santa_ana', child: Text('Santa Ana')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _categoriaRuta = v);
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _procesar,
                icon: const Icon(Icons.settings_ethernet),
                label: const Text(
                  'PROCESAR',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF7F6C),
                  foregroundColor: const Color(0xFF131622),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _GuardarRutaEnProgresoDialog extends StatefulWidget {
  const _GuardarRutaEnProgresoDialog();

  @override
  State<_GuardarRutaEnProgresoDialog> createState() =>
      _GuardarRutaEnProgresoDialogState();
}

class _GuardarRutaEnProgresoDialogState
    extends State<_GuardarRutaEnProgresoDialog> {
  late final TextEditingController _ctrl;
  String _cat = 'urbano';

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E2235),
      title: const Text(
        'Guardar Ruta',
        style: TextStyle(color: Colors.white),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Nombre de la línea',
            ),
          ),
          const SizedBox(height: 15),
          DropdownButtonFormField<String>(
            initialValue: _cat,
            dropdownColor: const Color(0xFF161925),
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'Empresa'),
            items: const [
              DropdownMenuItem(value: 'urbano', child: Text('Urbano')),
              DropdownMenuItem(value: 'santa_ana', child: Text('Santa Ana')),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _cat = v);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, (_ctrl.text.trim(), _cat)),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _FormularioCrearCategoriaSheet extends StatefulWidget {
  final MapStorage storage;
  final Set<String> slugsExistentes;

  const _FormularioCrearCategoriaSheet({
    required this.storage,
    required this.slugsExistentes,
  });

  @override
  State<_FormularioCrearCategoriaSheet> createState() =>
      _FormularioCrearCategoriaSheetState();
}

class _FormularioCrearCategoriaSheetState
    extends State<_FormularioCrearCategoriaSheet> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _slugCtrl;
  late final TextEditingController _descCtrl;

  int _iconoCode = Icons.place.codePoint;
  int _colorValue = ColoresCategoria.disponibles.first;
  bool _permiteResenas = true;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController();
    _slugCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _nombreCtrl.addListener(_onNombreChanged);
  }

  @override
  void dispose() {
    _nombreCtrl.removeListener(_onNombreChanged);
    _nombreCtrl.dispose();
    _slugCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _onNombreChanged() {
    if (_slugCtrl.text.isEmpty ||
        _slugCtrl.text == _slugify(_nombreCtrl.text)) {
      final nuevo = _slugify(_nombreCtrl.text);
      if (nuevo != _slugCtrl.text) {
        setState(() => _slugCtrl.text = nuevo);
      }
    }
  }

  static String _slugify(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll(RegExp(r'ñ'), 'n')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) {
      _snack('Escribí un nombre para la categoría');
      return;
    }

    final slugRaw = _slugCtrl.text.trim().isEmpty
        ? _slugify(nombre)
        : _slugCtrl.text.trim();
    final slug = _slugify(slugRaw);

    if (slug.isEmpty) {
      _snack('El identificador no es válido (solo letras y números)');
      return;
    }

    if (widget.slugsExistentes.contains(slug)) {
      _snack('Ya existe una categoría con ese identificador');
      return;
    }

    setState(() => _guardando = true);

    final existe = await widget.storage.existeCategoria(slug);
    if (!mounted) return;
    if (existe) {
      setState(() => _guardando = false);
      _snack('Ya existe una categoría con ese identificador');
      return;
    }

    final nueva = CategoriaLugar(
      id: slug,
      nombre: nombre,
      descripcion: _descCtrl.text.trim(),
      iconoCode: _iconoCode,
      colorValue: _colorValue,
      permiteResenas: _permiteResenas,
      esDefault: false,
    );

    final ok = await widget.storage.guardarCategoria(nueva);
    if (!mounted) return;
    setState(() => _guardando = false);

    if (!ok) {
      _snack('No se pudo guardar la categoría');
      return;
    }

    Navigator.pop(context, nueva);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Nueva categoría',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nombre visible',
                hintText: 'Ej: Hospitales, Policía, Escuelas',
                hintStyle: TextStyle(color: Colors.white24),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _slugCtrl,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontFamily: 'monospace',
              ),
              decoration: const InputDecoration(
                labelText: 'Identificador (slug)',
                hintText: 'se genera automáticamente',
                hintStyle: TextStyle(color: Colors.white24),
                helperText:
                    'Solo letras minúsculas, números y guiones bajos.',
                helperStyle: TextStyle(color: Colors.white38, fontSize: 10),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Descripción breve (opcional)',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            const Text(
              'Ícono',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: IconosCategoria.disponibles.map((ic) {
                final sel = ic.codePoint == _iconoCode;
                return GestureDetector(
                  onTap: () => setState(() => _iconoCode = ic.codePoint),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: sel
                          ? const Color(0xFFFF7F6C).withValues(alpha: 0.2)
                          : const Color(0xFF1E2235),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: sel
                            ? const Color(0xFFFF7F6C)
                            : Colors.white10,
                        width: sel ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      ic,
                      color: sel ? const Color(0xFFFF7F6C) : Colors.white70,
                      size: 22,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            const Text(
              'Color',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ColoresCategoria.disponibles.map((c) {
                final sel = c == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = c),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? Colors.white : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E2235),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: SwitchListTile(
                title: const Text(
                  'Permitir reseñas',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: const Text(
                  'Los lugares creados en esta categoría podrán recibir reseñas.',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
                value: _permiteResenas,
                activeThumbColor: Colors.greenAccent,
                activeTrackColor: Colors.greenAccent.withValues(alpha: 0.5),
                onChanged: (v) => setState(() => _permiteResenas = v),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _guardando ? null : _guardar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF7F6C),
                  foregroundColor: const Color(0xFF131622),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _guardando
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Color(0xFF131622),
                          strokeWidth: 2.4,
                        ),
                      )
                    : const Text(
                        'CREAR CATEGORÍA',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _PasswordAdminDialog extends StatefulWidget {
  final String? titulo;
  final String? subtitulo;

  const _PasswordAdminDialog({this.titulo, this.subtitulo});

  @override
  State<_PasswordAdminDialog> createState() => _PasswordAdminDialogState();
}

class _PasswordAdminDialogState extends State<_PasswordAdminDialog> {
  final _passCtrl = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        setState(() {
          _cargando = false;
          _error = 'No hay sesión activa';
        });
        return;
      }
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: _passCtrl.text,
      );
      await user.reauthenticateWithCredential(cred);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      var msg = 'Contraseña incorrecta';
      if (e.code == 'too-many-requests') {
        msg = 'Demasiados intentos. Esperá unos minutos.';
      } else if (e.code == 'network-request-failed') {
        msg = 'Sin conexión. Revisá tu internet.';
      }
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = msg;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = 'Error inesperado. Intentá de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E2235),
      title: Text(
        widget.titulo ?? 'Confirmar contraseña',
        style: const TextStyle(color: Colors.white),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.subtitulo != null) ...[
            Text(
              widget.subtitulo!,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _passCtrl,
            obscureText: true,
            autofocus: true,
            enabled: !_cargando,
            style: const TextStyle(color: Colors.white),
            onSubmitted: (_) {
              if (!_cargando) _confirmar();
            },
            decoration: const InputDecoration(
              labelText: 'Contraseña de admin',
              labelStyle: TextStyle(color: Colors.white54),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 11),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _cargando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _cargando ? null : _confirmar,
          child: _cargando
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirmar'),
        ),
      ],
    );
  }
}