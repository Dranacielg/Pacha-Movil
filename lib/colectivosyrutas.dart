import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'map_data.dart';
import 'map_storage.dart';
import 'widgets/ruta_map.dart';

class ColectivosY_Rutas extends StatefulWidget {
  final LatLng? destinoInicial;
  final String? nombreDestino;

  const ColectivosY_Rutas({
    super.key,
    this.destinoInicial,
    this.nombreDestino,
  });

  @override
  State<ColectivosY_Rutas> createState() => _ColectivosY_RutasState();
}

class _ColectivosY_RutasState extends State<ColectivosY_Rutas> {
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

  String lineaSeleccionada = 'Urbano';

  final MapStorage _storage = MapStorage();
  final GlobalKey<RutaMapState> _mapKey = GlobalKey<RutaMapState>();
  final TextEditingController _busquedaCtrl = TextEditingController();

  List<PuntoInteres> _puntos = [];
  List<RutaColectivo> _rutas = [];
  StreamSubscription? _subPuntos;
  StreamSubscription? _subRutas;


  RutaColectivo? _rutaSeleccionada;

  LatLng? _destinoTocado;
  LatLng? _miUbicacion;
  final List<LatLng> _paradasCercanasAlDestino = [];
  LatLng? _paradaSubida;
  LatLng? _paradaBajada;
  bool _calculandoRuta = false;
  bool _modoMira = false;
  List<Map<String, dynamic>> _resultadosRutas = [];

  bool _mapaMaximizado = false;
  final Completer<void> _rutasListas = Completer<void>();

  @override
  void initState() {
    super.initState();
    if (widget.destinoInicial != null) {
      _destinoTocado = widget.destinoInicial;
      _calculandoRuta = true;
    }
    _inicializar();
    _subPuntos = _storage.streamPuntos().listen(
      (data) {
        if (!mounted) return;
        setState(() => _puntos = data);
      },
      onError: (e) {
        debugPrint('Error streamPuntos: $e');
      },
    );
    _subRutas = _storage.streamRutas().listen(
      (data) {
        if (!mounted) return;
        setState(() => _rutas = data);
        if (!_rutasListas.isCompleted) _rutasListas.complete();
      },
      onError: (e) {
        debugPrint('Error streamRutas: $e');
        if (!_rutasListas.isCompleted) _rutasListas.complete();
      },
    );
  }

  Future<void> _inicializar() async {
    await _obtenerUbicacionActual();
    if (!mounted) return;
    if (widget.destinoInicial == null) return;

    if (_miUbicacion == null) {
      setState(() => _calculandoRuta = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Necesitamos tu ubicación GPS para calcular los colectivos',
          ),
        ),
      );
      return;
    }

    if (widget.nombreDestino != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '🚌 Buscando colectivos para ${widget.nombreDestino}...',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }

    await _rutasListas.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () {
        debugPrint('⏱ Timeout esperando rutas; analizando igual');
      },
    );
    if (!mounted) return;

    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    _analizarDestino(widget.destinoInicial!);
  }

  @override
  void dispose() {
    _subPuntos?.cancel();
    _subRutas?.cancel();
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

    if (_modoMira) {
      setState(() => _modoMira = false);
      return;
    }

    if (_rutaSeleccionada != null || _destinoTocado != null) {
      _limpiarSeleccion();
      return;
    }
  }

  Future<void> _obtenerUbicacionActual() async {
    try {
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() => _miUbicacion = LatLng(pos.latitude, pos.longitude));
    } catch (e) {
      debugPrint('Error GPS: $e');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // DETECCIÓN DE LOOP
  // ═══════════════════════════════════════════════════════════
  bool _esRutaLoop(RutaColectivo ruta) {
    if (ruta.paradas.length < 3) return false;
    const Distance d = Distance();
    final gap = d.as(
      LengthUnit.Meter,
      ruta.paradas.first,
      ruta.paradas.last,
    );
    return gap < 100;
  }

  // ═══════════════════════════════════════════════════════════
  // VALIDACIÓN DEL PAR (subida, bajada)
  // ═══════════════════════════════════════════════════════════
  bool _parValido(
    int i,
    int j,
    RutaColectivo ruta, {
    required bool esLoop,
  }) {
    final inicio = ruta.indiceInicio ?? 0;
    final retorno = ruta.indiceRetorno;

    if (i < inicio || j < inicio) return false;
    if (i == j) return false;

    if (retorno == null) {
      if (esLoop) return true;
      return i < j;
    }

    final iEnIda = i <= retorno;
    final jEnIda = j <= retorno;

    if (iEnIda && jEnIda) return i < j;
    if (!iEnIda && !jEnIda) return i < j;
    if (iEnIda && !jEnIda) return true;
    if (!iEnIda && jEnIda) return esLoop;
    return false;
  }

  int _calcularSaltos(
    int i,
    int j,
    int totalParadas, {
    required bool esLoop,
  }) {
    if (!esLoop) return (j - i).abs();
    if (j >= i) return j - i;
    return (totalParadas - i) + j;
  }

  String _calcularSentido(int i, int j, {required bool esLoop}) {
    if (i < j) return 'Hacia el final de la línea';
    if (esLoop) return 'Dando la vuelta al recorrido';
    return 'Hacia el inicio de la línea';
  }

  Future<void> _analizarDestino(LatLng destino) async {
    if (_miUbicacion == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Necesitamos tu ubicación GPS para calcular'),
        ),
      );
      return;
    }
    setState(() {
      _destinoTocado = destino;
      _calculandoRuta = true;
      _rutaSeleccionada = null;
      _paradaSubida = null;
      _paradaBajada = null;
      _paradasCercanasAlDestino.clear();
      _modoMira = false;
      _resultadosRutas.clear();
    });

    const Distance dist = Distance();
    final resultados = <Map<String, dynamic>>[];

    const double maxCaminataSubida = 2000;
    const double maxCaminataBajada = 1500;
    const double pesoPorParada = 10;

    for (var ruta in _rutas) {
      final paradas = ruta.paradas;
      if (paradas.length < 2) continue;

      final esLoop = _esRutaLoop(ruta);

      final distOrigen = List<double>.filled(paradas.length, double.infinity);
      final distDestino = List<double>.filled(paradas.length, double.infinity);

      for (int i = 0; i < paradas.length; i++) {
        distOrigen[i] = dist.as(LengthUnit.Meter, paradas[i], _miUbicacion!);
        distDestino[i] = dist.as(LengthUnit.Meter, paradas[i], destino);
      }

      double mejorCosto = double.infinity;
      int mejorSubida = -1;
      int mejorBajada = -1;

      for (int i = 0; i < paradas.length; i++) {
        if (distOrigen[i] > maxCaminataSubida) continue;

        for (int j = 0; j < paradas.length; j++) {
          if (j == i) continue;
          if (distDestino[j] > maxCaminataBajada) continue;
          if (!_parValido(i, j, ruta, esLoop: esLoop)) continue;

          final saltos = _calcularSaltos(
            i,
            j,
            paradas.length,
            esLoop: esLoop,
          );

          final costo =
              distOrigen[i] + distDestino[j] + saltos * pesoPorParada;

          if (costo < mejorCosto) {
            mejorCosto = costo;
            mejorSubida = i;
            mejorBajada = j;
          }
        }
      }

      if (mejorSubida != -1 && mejorBajada != -1) {
        final paradaSubida = paradas[mejorSubida];
        final paradaBajada = paradas[mejorBajada];
        final saltos = _calcularSaltos(
          mejorSubida,
          mejorBajada,
          paradas.length,
          esLoop: esLoop,
        );

        resultados.add({
          'ruta': ruta,
          'paradaSubida': paradaSubida,
          'distanciaSubida': distOrigen[mejorSubida],
          'paradaBajada': paradaBajada,
          'distanciaBajada': distDestino[mejorBajada],
          'paradasRecorrido': saltos,
          'sentido': _calcularSentido(
            mejorSubida,
            mejorBajada,
            esLoop: esLoop,
          ),
        });

        if (!_paradasCercanasAlDestino.contains(paradaBajada)) {
          _paradasCercanasAlDestino.add(paradaBajada);
        }
      }
    }

    resultados.sort((a, b) {
      final costA = (a['distanciaSubida'] as double) +
          (a['distanciaBajada'] as double) +
          (a['paradasRecorrido'] as int) * pesoPorParada;
      final costB = (b['distanciaSubida'] as double) +
          (b['distanciaBajada'] as double) +
          (b['paradasRecorrido'] as int) * pesoPorParada;
      return costA.compareTo(costB);
    });

    if (!mounted) return;
    setState(() {
      _calculandoRuta = false;
      _resultadosRutas = resultados;
    });

    if (resultados.isNotEmpty) {
      _mostrarPanelResultados(resultados);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No hay colectivos que te sirvan para ese viaje.\n'
            'Las paradas más cercanas están a más de 2 km.',
          ),
        ),
      );
    }
  }

  void _mostrarPanelResultados(List<Map<String, dynamic>> rutasCercanas) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final surface = _surface(sheetContext);
        final bg = _bg(sheetContext);
        final text = _text(sheetContext);
        final muted = _muted(sheetContext);
        final accent = _accent(sheetContext);
        final border = _border(sheetContext);
        final dark = _isDark(sheetContext);

        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Container(
              color: surface,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.5,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 10, bottom: 8),
                        width: 40,
                        height: 5,
                        decoration: BoxDecoration(
                          color: dark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              rutasCercanas.length == 1
                                  ? '1 línea te sirve'
                                  : '${rutasCercanas.length} líneas te sirven',
                              style: TextStyle(
                                color: text,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: muted,
                            ),
                            tooltip: 'Limpiar selección',
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _limpiarSeleccion();
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Tocá una línea para ver su recorrido en el mapa. '
                        'La lista se minimiza sola; volvé a abrirla con "Ver N líneas".',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Divider(color: border, height: 1),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: rutasCercanas.length,
                        itemBuilder: (context, index) {
                          final item = rutasCercanas[index];
                          final ruta = item['ruta'] as RutaColectivo;
                          final distSubida = item['distanciaSubida'] as double;
                          final distBajada = item['distanciaBajada'] as double;
                          final sentido = item['sentido'] as String;
                          final isSelected = _rutaSeleccionada?.id == ruta.id;

                          return ListTile(
                            selected: isSelected,
                            selectedTileColor: bg,
                            leading:
                                Icon(Icons.directions_bus, color: ruta.color),
                            title: Text(
                              ruta.nombre,
                              style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (ruta.empresa.isNotEmpty)
                                  Text(
                                    ruta.empresa,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                Text(
                                  'Sube a ${distSubida.toStringAsFixed(0)}m de ti',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  'Baja a ${distBajada.toStringAsFixed(0)}m del destino',
                                  style: const TextStyle(
                                    color: Colors.deepOrange,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  sentido,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 10,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_circle,
                                    color: accent,
                                  )
                                : Icon(
                                    Icons.arrow_forward_ios,
                                    size: 14,
                                    color: dark ? Colors.white38 : Colors.black38,
                                  ),
                            onTap: () {
                              setState(() {
                                _rutaSeleccionada = ruta;
                                _paradaSubida = item['paradaSubida'];
                                _paradaBajada = item['paradaBajada'];
                              });
                              Navigator.pop(sheetContext);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _limpiarSeleccion() {
    setState(() {
      _destinoTocado = null;
      _paradaSubida = null;
      _paradaBajada = null;
      _rutaSeleccionada = null;
      _paradasCercanasAlDestino.clear();
      _modoMira = false;
      _resultadosRutas.clear();
    });
  }

  Widget _botonZoomParada(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String tooltip,
    required LatLng parada,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _surface(context),
        borderRadius: BorderRadius.circular(20),
        elevation: 4,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _mapKey.currentState?.moverCamara(parada, 16.5),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }

  static int _compararNatural(String a, String b) {
    final regex = RegExp(r'(\d+)|(\D+)');
    final partesA =
        regex.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final partesB =
        regex.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();

    final n = partesA.length < partesB.length ? partesA.length : partesB.length;
    for (int i = 0; i < n; i++) {
      final pA = partesA[i];
      final pB = partesB[i];
      final numA = int.tryParse(pA);
      final numB = int.tryParse(pB);

      int cmp;
      if (numA != null && numB != null) {
        cmp = numA.compareTo(numB);
      } else {
        cmp = pA.compareTo(pB);
      }
      if (cmp != 0) return cmp;
    }
    return partesA.length.compareTo(partesB.length);
  }

  Widget _buildMapaStack(BuildContext context) {
    final surface = _surface(context);
    final text = _text(context);
    final accent = _accent(context);
    final dark = _isDark(context);

    return Stack(
      children: [
        RutaMap(
          key: _mapKey,
          mostrarRutas: true,
          mostrarColectivos: false,
          mostrarEventos: false,
          mostrarLugares: false,
          puntos: _puntos,
          rutas: _rutaSeleccionada == null ? const [] : [_rutaSeleccionada!],
          destinoSeleccionado: _destinoTocado,
          paradasCercanas: _paradasCercanasAlDestino,
          paradaSubida: _paradaSubida,
          paradaBajada: _paradaBajada,
          modoAgregarPunto: false,
        ),
        if (_calculandoRuta)
          Center(
            child: CircularProgressIndicator(
              color: accent,
            ),
          ),
        if (_modoMira)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add,
                      size: 40,
                      color: accent,
                      shadows: [
                        Shadow(
                          color: dark ? Colors.black : Colors.white,
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Text(
                        'Elegí tu destino',
                        style: TextStyle(
                          color: text,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!_modoMira && _destinoTocado == null && !_calculandoRuta)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: () => setState(() => _modoMira = true),
                icon: const Icon(Icons.gps_fixed, size: 18),
                label: const Text('¿A dónde querés ir?'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryViolet,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 4,
                ),
              ),
            ),
          ),
        if (!_modoMira &&
            _destinoTocado != null &&
            _resultadosRutas.isNotEmpty)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _mostrarPanelResultados(_resultadosRutas),
                    icon: const Icon(Icons.list, size: 18),
                    label: Text(
                      'Ver ${_resultadosRutas.length} '
                      'línea${_resultadosRutas.length == 1 ? "" : "s"}',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: surface,
                      foregroundColor: text,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 4,
                    ),
                  ),
                  if (_rutaSeleccionada != null &&
                      _paradaSubida != null &&
                      _paradaBajada != null) ...[
                    const SizedBox(width: 8),
                    _botonZoomParada(
                      context,
                      icon: Icons.directions_walk,
                      color: Colors.green,
                      tooltip: 'Ir a la parada de subida',
                      parada: _paradaSubida!,
                    ),
                    const SizedBox(width: 8),
                    _botonZoomParada(
                      context,
                      icon: Icons.flag,
                      color: Colors.deepOrange,
                      tooltip: 'Ir a la parada de bajada',
                      parada: _paradaBajada!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (_modoMira)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: () => setState(() => _modoMira = false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: surface,
                    foregroundColor: text,
                  ),
                  child: const Text('Cancelar'),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    final centro = _mapKey.currentState?.getCentroActual();
                    if (centro != null) _analizarDestino(centro);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Confirmar'),
                ),
              ],
            ),
          ),
        if (!_modoMira)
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
                  onTap: () {
                    _obtenerUbicacionActual();
                    _mapKey.currentState?.centrarEnMiUbicacion();
                  },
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
              'assets/colesyrutas.jpeg',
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
                          'Colectivos y rutas',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_destinoTocado != null || _rutaSeleccionada != null)
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: _limpiarSeleccion,
                        ),
                    ],
                  ),
                  const Text(
                    'Líneas, recorridos y cómo llegar a tu destino.',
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
        onChanged: (_) => setState(() {}),
        style: TextStyle(color: text, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Buscar línea o empresa...',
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
                    setState(() {});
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
        'Colectivos y rutas',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      backgroundColor: maximizado ? surface : Colors.transparent,
      elevation: 0,
      foregroundColor: text,
      actions: [
        if (_destinoTocado != null || _rutaSeleccionada != null)
          IconButton(
            icon: Icon(Icons.close, color: text),
            onPressed: _limpiarSeleccion,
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
      body: ClipRRect(
        borderRadius: BorderRadius.zero,
        child: _buildMapaStack(context),
      ),
      bottomNavigationBar: _buildBottomNav(context, 1),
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

    final filtro = lineaSeleccionada == 'Urbano' ? 'urbano' : 'santa_ana';
    final query = _busquedaCtrl.text.trim().toLowerCase();
    final rutasDeLaPestana = _rutas
        .where((r) => r.categoriaRuta == filtro)
        .where(
          (r) =>
              query.isEmpty ||
              r.nombre.toLowerCase().contains(query) ||
              r.empresa.toLowerCase().contains(query),
        )
        .toList()
      ..sort((a, b) => _compararNatural(a.nombre, b.nombre));

    return Scaffold(
      backgroundColor: bg,
      body: Column(
        children: [
          _buildTopBanner(context),
          const SizedBox(height: 8),
          Container(
            height: 250,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildMapaStack(context),
            ),
          ),
          const SizedBox(height: 14),

          // Toggle Urbano / Santa Ana
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          lineaSeleccionada = 'Urbano';
                          _busquedaCtrl.clear();
                        });
                        _limpiarSeleccion();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: lineaSeleccionada == 'Urbano'
                              ? const Color.fromARGB(255, 160, 24, 24)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Urbano',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: lineaSeleccionada == 'Urbano'
                                ? Colors.white
                                : muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          lineaSeleccionada = 'Santa Ana';
                          _busquedaCtrl.clear();
                        });
                        _limpiarSeleccion();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: lineaSeleccionada == 'Santa Ana'
                              ? const Color.fromARGB(255, 219, 223, 7)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Santa Ana',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: lineaSeleccionada == 'Santa Ana'
                                ? const Color.fromARGB(255, 44, 41, 41)
                                : muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          _buildBuscador(context),
          const SizedBox(height: 10),

          Expanded(
            child: rutasDeLaPestana.isEmpty
                ? Center(
                    child: Text(
                      _busquedaCtrl.text.trim().isNotEmpty
                          ? 'No hay líneas que coincidan con "${_busquedaCtrl.text.trim()}"'
                          : 'No hay líneas guardadas',
                      style: TextStyle(color: muted),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: rutasDeLaPestana.length,
                    itemBuilder: (context, index) {
                      final ruta = rutasDeLaPestana[index];
                      final isSelected = _rutaSeleccionada?.id == ruta.id;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _limpiarSeleccion();
                            } else {
                              _rutaSeleccionada = ruta;
                              _destinoTocado = null;
                              _paradaSubida = null;
                              _paradaBajada = null;
                              _modoMira = false;
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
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
                          child: Row(
                            children: [
                              Image.asset(
                                ruta.categoriaRuta == 'urbano'
                                    ? 'assets/urbanologo.png'
                                    : 'assets/santa_logo.png',
                                width: 40,
                                height: 40,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                  Icons.directions_bus,
                                  color: ruta.color,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ruta.nombre,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: text,
                                      ),
                                    ),
                                    if (ruta.empresa.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          ruta.empresa,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: accent,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: accent,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(context, 1),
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
          if (index == 2) Navigator.pushReplacementNamed(context, '/eventos');
          if (index == 3) Navigator.pushReplacementNamed(context, '/lugares');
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
    final ui.Path path = ui.Path();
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