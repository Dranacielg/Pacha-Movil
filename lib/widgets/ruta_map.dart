import 'dart:io';
import 'dart:math' as math;

// ── Mapas ──
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:latlong2/latlong.dart';

// ── Geolocalización ──
import 'package:geolocator/geolocator.dart';

// ── Caché de tiles ──
import 'package:http_cache_core/http_cache_core.dart';
import 'package:http_cache_file_store/http_cache_file_store.dart';
import 'package:path_provider/path_provider.dart';

import '../map_data.dart';

class RutaMap extends StatefulWidget {
  final bool mostrarRutas;
  final bool mostrarLugares;
  final bool mostrarEventos;
  final bool mostrarColectivos;
  final List<PuntoInteres> puntos;
  final List<RutaColectivo> rutas;

  final bool modoAgregarPunto;
  final bool modoAgregarRuta;
  final List<LatLng> rutaEnProgreso;

  // ⬇️ NUEVO: puntos que son paradas del trazo en progreso
  final List<LatLng> paradasEnProgreso;

  final Function(LatLng)? onMapTap;

  final LatLng? destinoSeleccionado;
  final List<LatLng>? paradasCercanas;
  final LatLng? paradaRecomendada;
  final LatLng? paradaSubida;
  final LatLng? paradaBajada;

  final String? idPuntoDestacado;
  final String? idRutaDestacada;
  final bool mostrarNumerosParadas;

  final bool mostrarFlechasDireccion;

  const RutaMap({
    super.key,
    required this.mostrarRutas,
    required this.mostrarLugares,
    required this.mostrarEventos,
    required this.mostrarColectivos,
    required this.puntos,
    required this.rutas,
    this.modoAgregarPunto = false,
    this.modoAgregarRuta = false,
    this.rutaEnProgreso = const [],
    this.paradasEnProgreso = const [],   // ⬅️ NUEVO
    this.onMapTap,
    this.destinoSeleccionado,
    this.paradasCercanas,
    this.paradaRecomendada,
    this.paradaSubida,
    this.paradaBajada,
    this.idPuntoDestacado,
    this.idRutaDestacada,
    this.mostrarNumerosParadas = false,
    this.mostrarFlechasDireccion = true,
  });

  @override
  State<RutaMap> createState() => RutaMapState();
}

class RutaMapState extends State<RutaMap> {
  static const LatLng _initialCenter = LatLng(-24.1858, -65.2995);
  final MapController _mapController = MapController();
  CacheStore? _cacheStore;
  double _currentZoom = 13.0;

  static const String _stadiaUrl =
      'https://tiles.stadiamaps.com/tiles/alidade_smooth/{z}/{x}/{y}.png'
      '?api_key=fd585fe6-8299-4dba-b57b-cf34b30288ae';

  @override
  void initState() {
    super.initState();
    _initCacheStore();
  }

  Future<void> _initCacheStore() async {
    final dir = await getApplicationSupportDirectory();
    final storePath = '${dir.path}${Platform.pathSeparator}MapTiles';
    if (!mounted) return;
    setState(() {
      _cacheStore = FileCacheStore(storePath);
    });
  }

  Future<void> centrarEnMiUbicacion() async {
    final servicioActivo = await Geolocator.isLocationServiceEnabled();
    if (!servicioActivo) return;

    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied ||
        permiso == LocationPermission.deniedForever) {
      return;
    }

    final posicion = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
    if (!mounted) return;
    _mapController.move(LatLng(posicion.latitude, posicion.longitude), 16);
  }

  void moverCamara(LatLng punto, double zoom) {
    _mapController.move(punto, zoom);
  }

  LatLng getCentroActual() {
    return _mapController.camera.center;
  }

  // ═══════════════════════════════════════════════════════════
  // FLECHAS DE DIRECCIÓN
  // ═══════════════════════════════════════════════════════════
  double _calcularBearing(LatLng desde, LatLng hasta) {
    final lat1 = desde.latitude * math.pi / 180.0;
    final lat2 = hasta.latitude * math.pi / 180.0;
    final dLon = (hasta.longitude - desde.longitude) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return math.atan2(y, x) * 180.0 / math.pi;
  }

  double _espaciadoFlechas() {
    if (_currentZoom <= 11) return 800;
    if (_currentZoom <= 13) return 350;
    if (_currentZoom <= 15) return 200;
    if (_currentZoom <= 17) return 120;
    return 70;
  }

  double _tamFlecha() {
    if (_currentZoom >= 16) return 22;
    if (_currentZoom >= 13) return 18;
    return 14;
  }

  List<Marker> _generarFlechasDeRuta(RutaColectivo ruta) {
    final flechas = <Marker>[];
    final puntos = ruta.puntosTrazo;
    if (puntos.length < 2) return flechas;

    final espaciadoMetros = _espaciadoFlechas();
    final tamFlecha = _tamFlecha();

    const Distance dist = Distance();
    double acumulado = 0;

    for (int i = 1; i < puntos.length; i++) {
      final segmento = dist.as(LengthUnit.Meter, puntos[i - 1], puntos[i]);
      acumulado += segmento;

      if (acumulado >= espaciadoMetros) {
        final bearing = _calcularBearing(puntos[i - 1], puntos[i]);
        flechas.add(
          Marker(
            point: puntos[i],
            width: tamFlecha + 4,
            height: tamFlecha + 4,
            child: Transform.rotate(
              angle: bearing * math.pi / 180.0,
              child: Icon(
                Icons.navigation,
                color: Colors.white,
                size: tamFlecha,
                shadows: const [
                  Shadow(
                    color: Colors.black87,
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        );
        acumulado = 0;
      }
    }

    return flechas;
  }

  @override
  Widget build(BuildContext context) {
    if (_cacheStore == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final puntosFiltrados = widget.puntos.where((p) {
      if (p.categoria == 'lugar' && widget.mostrarLugares) return true;
      if (p.categoria == 'evento' && widget.mostrarEventos) return true;
      if (p.categoria == 'colectivo' && widget.mostrarColectivos) return true;
      return false;
    }).toList();

    final double sizeBrillo =
        _currentZoom >= 15 ? 46 : (_currentZoom >= 12 ? 32 : 18);
    final double sizeIcono =
        _currentZoom >= 15 ? 24 : (_currentZoom >= 12 ? 16 : 10);
    final double blurBrillo =
        _currentZoom >= 15 ? 12 : (_currentZoom >= 12 ? 6 : 3);

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _initialCenter,
        initialZoom: 13,
        minZoom: 3,
        maxZoom: 20,
        onPositionChanged: (camera, hasGesture) {
          if (camera.zoom != _currentZoom) {
            setState(() => _currentZoom = camera.zoom);
          }
        },
        onTap: (widget.modoAgregarPunto || widget.modoAgregarRuta) &&
                widget.onMapTap != null
            ? (tapPosition, point) => widget.onMapTap!(point)
            : null,
      ),
      children: [
        TileLayer(
          urlTemplate: _stadiaUrl,
          userAgentPackageName: 'com.example.definitiva',
          maxNativeZoom: 20,
          tileProvider: CachedTileProvider(
            store: _cacheStore!,
            maxStale: const Duration(days: 30),
          ),
        ),

        // ── Rutas de colectivos (con glow para la destacada) ──
        if (widget.mostrarRutas)
          PolylineLayer(
            polylines: [
              ...widget.rutas
                  .where((r) => r.id == widget.idRutaDestacada)
                  .map(
                    (ruta) => Polyline(
                      points: ruta.puntosTrazo,
                      color: ruta.color.withValues(alpha: 0.35),
                      strokeWidth: 16.0,
                    ),
                  ),
              ...widget.rutas.map(
                (ruta) {
                  final esDestacada = ruta.id == widget.idRutaDestacada;
                  return Polyline(
                    points: ruta.puntosTrazo,
                    color: ruta.color,
                    strokeWidth: esDestacada ? 6.0 : 4.0,
                  );
                },
              ),
            ],
          ),

        // ── Flechas de dirección sobre las rutas ──
        if (widget.mostrarRutas &&
            widget.mostrarFlechasDireccion &&
            widget.rutas.isNotEmpty)
          MarkerLayer(
            markers: widget.rutas
                .expand((ruta) => _generarFlechasDeRuta(ruta))
                .toList(),
          ),

        // ── Paradas de rutas guardadas (numeradas si hay destacada) ──
        if (widget.mostrarRutas)
          MarkerLayer(
            markers: widget.rutas.expand((ruta) {
              final esDestacada = ruta.id == widget.idRutaDestacada;
              final numerar = widget.mostrarNumerosParadas && esDestacada;

              return ruta.paradas.asMap().entries.map((entry) {
                final i = entry.key;
                final parada = entry.value;

                if (numerar) {
                  return Marker(
                    point: parada,
                    width: 30,
                    height: 30,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: ruta.color, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: ruta.color.withValues(alpha: 0.6),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: ruta.color,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return Marker(
                  point: parada,
                  width: 12,
                  height: 12,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black54, width: 2),
                    ),
                  ),
                );
              });
            }).toList(),
          ),

        // ── Ruta en progreso (modo administrador): línea naranja ──
        if (widget.rutaEnProgreso.isNotEmpty)
          PolylineLayer(
            polylines: [
              Polyline(
                points: widget.rutaEnProgreso,
                color: Colors.orangeAccent,
                strokeWidth: 5.0,
              ),
            ],
          ),

        // ── Puntos del trazo que NO son paradas: naranja chiquito ──
        if (widget.rutaEnProgreso.isNotEmpty)
          MarkerLayer(
            markers: widget.rutaEnProgreso
                .where((p) => !widget.paradasEnProgreso.contains(p))
                .map((punto) {
                  return Marker(
                    point: punto,
                    width: 12,
                    height: 12,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withValues(alpha: 0.7),
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                }).toList(),
          ),

        // ── Puntos que SÍ son paradas del trazo: verde con check ──
        if (widget.paradasEnProgreso.isNotEmpty)
          MarkerLayer(
            markers: widget.paradasEnProgreso.map((parada) {
              return Marker(
                point: parada,
                width: 26,
                height: 26,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF00E676),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00E676).withValues(alpha: 0.6),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              );
            }).toList(),
          ),

        // ── Puntos de interés (con destaque si está seleccionado) ──
        if (puntosFiltrados.isNotEmpty)
          MarkerLayer(
            markers: puntosFiltrados.map((punto) {
              final esDestacado = punto.id == widget.idPuntoDestacado;

              final double sizeBase = esDestacado
                  ? (_currentZoom >= 15 ? 30 : (_currentZoom >= 12 ? 22 : 14))
                  : (_currentZoom >= 15 ? 22 : (_currentZoom >= 12 ? 14 : 8));
              final double blurGlow = esDestacado
                  ? (_currentZoom >= 15 ? 28 : (_currentZoom >= 12 ? 18 : 10))
                  : (_currentZoom >= 15 ? 16 : (_currentZoom >= 12 ? 8 : 4));

              final Color colorPunto = punto.categoria == 'evento'
                  ? const Color(0xFFFF4081)
                  : const Color(0xFF00E5FF);

              return Marker(
                point: punto.punto,
                width: sizeBase * 3,
                height: sizeBase * 3,
                child: Center(
                  child: Container(
                    width: sizeBase,
                    height: sizeBase,
                    decoration: BoxDecoration(
                      color: colorPunto,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: esDestacado
                            ? 3
                            : (_currentZoom >= 12 ? 2 : 1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colorPunto.withValues(
                            alpha: esDestacado ? 1.0 : 0.8,
                          ),
                          blurRadius: blurGlow,
                          spreadRadius:
                              esDestacado ? blurGlow / 2 : blurGlow / 3,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

        // ── Destino seleccionado (colectivos) ──
        if (widget.destinoSeleccionado != null)
          MarkerLayer(
            markers: [
              Marker(
                point: widget.destinoSeleccionado!,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  color: Colors.blueAccent,
                  size: 40,
                  shadows: [Shadow(color: Colors.black, blurRadius: 5)],
                ),
              ),
            ],
          ),

        // ── Paradas cercanas al destino (colectivos) ──
        if (widget.paradasCercanas != null &&
            widget.paradasCercanas!.isNotEmpty)
          MarkerLayer(
            markers: widget.paradasCercanas!.map((parada) {
              return Marker(
                point: parada,
                width: 16,
                height: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black45, width: 1.5),
                  ),
                ),
              );
            }).toList(),
          ),

        // ── Parada de subida (colectivos) ──
        if (widget.paradaSubida != null)
          MarkerLayer(
            markers: [
              Marker(
                point: widget.paradaSubida!,
                width: sizeBrillo,
                height: sizeBrillo,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.greenAccent,
                        blurRadius: blurBrillo,
                        spreadRadius: blurBrillo / 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.directions_walk,
                    color: Colors.white,
                    size: sizeIcono,
                  ),
                ),
              ),
            ],
          ),

        // ── Parada de bajada (colectivos) ──
        if (widget.paradaBajada != null)
          MarkerLayer(
            markers: [
              Marker(
                point: widget.paradaBajada!,
                width: sizeBrillo,
                height: sizeBrillo,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orangeAccent,
                        blurRadius: blurBrillo,
                        spreadRadius: blurBrillo / 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.flag,
                    color: Colors.white,
                    size: sizeIcono,
                  ),
                ),
              ),
            ],
          ),

        const CurrentLocationLayer(),
      ],
    );
  }
}