import 'dart:io';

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
  final Function(LatLng)? onMapTap;

  final LatLng? destinoSeleccionado;
  final List<LatLng>? paradasCercanas;
  final LatLng? paradaRecomendada;
  final LatLng? paradaSubida;
  final LatLng? paradaBajada;

  // ⬇️ NUEVOS: selección exclusiva y paradas numeradas
  final String? idPuntoDestacado;
  final String? idRutaDestacada;
  final bool mostrarNumerosParadas;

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
    this.onMapTap,
    this.destinoSeleccionado,
    this.paradasCercanas,
    this.paradaRecomendada,
    this.paradaSubida,
    this.paradaBajada,
    this.idPuntoDestacado,
    this.idRutaDestacada,
    this.mostrarNumerosParadas = false,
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
              // Capa de "glow" solo para la ruta destacada
              ...widget.rutas
                  .where((r) => r.id == widget.idRutaDestacada)
                  .map(
                    (ruta) => Polyline(
                      points: ruta.puntosTrazo,
                      color: ruta.color.withValues(alpha: 0.35),
                      strokeWidth: 16.0,
                    ),
                  ),
              // Línea principal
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

        // ── Paradas (numeradas si hay ruta destacada + flag activo) ──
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

        // ── Ruta en progreso (modo administrador) ──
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

        if (widget.rutaEnProgreso.isNotEmpty)
          MarkerLayer(
            markers: widget.rutaEnProgreso.map((punto) {
              return Marker(
                point: punto,
                width: 20,
                height: 20,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.orangeAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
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
                          spreadRadius: esDestacado ? blurGlow / 2 : blurGlow / 3,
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