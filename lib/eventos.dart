import 'dart:async';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'colectivosyrutas.dart';
import 'map_data.dart';
import 'map_storage.dart';
import 'utils/map_launcher.dart';
import 'widgets/editor_punto.dart';
import 'widgets/ruta_map.dart';

class EventosScreen extends StatefulWidget {
  const EventosScreen({super.key});

  @override
  State<EventosScreen> createState() => _EventosScreenState();
}

class _EventosScreenState extends State<EventosScreen> {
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
  List<PuntoInteres> _eventosFiltrados = [];
  StreamSubscription? _subPuntos;
  Timer? _tickerEstado;

  PuntoInteres? _eventoSeleccionado;
  String _filtroFecha = 'todos';
  LatLng? _miUbicacion;

  bool _mapaMaximizado = false;

  bool get _esAdmin =>
      FirebaseAuth.instance.currentUser?.email == 'admin@pacha.com';

  static const _filtros = <Map<String, String>>[
    {'id': 'todos', 'label': 'Todos'},
    {'id': 'hoy', 'label': 'Hoy'},
    {'id': 'semana', 'label': 'Esta semana'},
    {'id': 'mes', 'label': 'Este mes'},
  ];

  @override
  void initState() {
    super.initState();
    _obtenerUbicacion();
    _subPuntos = _storage.streamPuntos().listen((data) {
      if (!mounted) return;
      setState(() {
        _todosLosPuntos = data;
        _actualizarLista();
      });
    });
    _tickerEstado = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subPuntos?.cancel();
    _tickerEstado?.cancel();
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
    if (_eventoSeleccionado != null) {
      setState(() => _eventoSeleccionado = null);
      return;
    }
  }

  Future<void> _obtenerUbicacion() async {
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
          accuracy: LocationAccuracy.medium,
        ),
      );
      if (!mounted) return;
      setState(() => _miUbicacion = LatLng(pos.latitude, pos.longitude));
    } catch (e) {
      debugPrint('Error GPS: $e');
    }
  }

  void _actualizarLista() {
    final ahora = DateTime.now();
    final inicioHoy =
        DateTime(ahora.year, ahora.month, ahora.day).millisecondsSinceEpoch;
    final finHoy = inicioHoy + const Duration(days: 1).inMilliseconds;
    final finSemana = inicioHoy + const Duration(days: 7).inMilliseconds;
    final finMes = inicioHoy + const Duration(days: 30).inMilliseconds;
    final query = _busquedaCtrl.text.trim().toLowerCase();

    _eventosFiltrados = _todosLosPuntos.where((p) {
      if (p.categoria != 'evento') return false;

      if (p.fechaFin != null && p.fechaFin! < ahora.millisecondsSinceEpoch) {
        return false;
      }

      if (_filtroFecha != 'todos') {
        final inicio = p.fechaInicio;
        if (inicio == null) return false;
        final fin =
            p.fechaFin ?? (inicio + const Duration(hours: 3).inMilliseconds);

        if (_filtroFecha == 'hoy') {
          if (fin < inicioHoy || inicio >= finHoy) return false;
        } else if (_filtroFecha == 'semana') {
          if (fin < inicioHoy || inicio >= finSemana) return false;
        } else if (_filtroFecha == 'mes') {
          if (fin < inicioHoy || inicio >= finMes) return false;
        }
      }

      if (query.isNotEmpty && !p.nombre.toLowerCase().contains(query)) {
        return false;
      }

      return true;
    }).toList();

    _eventosFiltrados.sort((a, b) {
      final aLive = _estaEnVivo(a);
      final bLive = _estaEnVivo(b);
      if (aLive != bLive) return aLive ? -1 : 1;
      if (a.fechaInicio == null) return 1;
      if (b.fechaInicio == null) return -1;
      return a.fechaInicio!.compareTo(b.fechaInicio!);
    });

    if (_eventoSeleccionado != null &&
        !_eventosFiltrados.any((e) => e.id == _eventoSeleccionado!.id)) {
      _eventoSeleccionado = null;
    }
  }

  bool _estaEnVivo(PuntoInteres evento) {
    if (evento.fechaInicio == null) return false;
    final ahora = DateTime.now().millisecondsSinceEpoch;
    final inicio = evento.fechaInicio!;
    final fin =
        evento.fechaFin ?? (inicio + const Duration(hours: 3).inMilliseconds);
    return ahora >= inicio && ahora <= fin;
  }

  String _formatearFecha(int? timestamp) {
    if (timestamp == null) return 'Fecha a confirmar';
    final fecha = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final ahora = DateTime.now();
    final soloFecha = DateTime(fecha.year, fecha.month, fecha.day);
    final soloHoy = DateTime(ahora.year, ahora.month, ahora.day);
    final diffDias = soloFecha.difference(soloHoy).inDays;

    String diaStr;
    if (diffDias == 0) {
      diaStr = 'Hoy';
    } else if (diffDias == 1) {
      diaStr = 'Mañana';
    } else if (diffDias == -1) {
      diaStr = 'Ayer';
    } else if (diffDias > 1 && diffDias <= 7) {
      diaStr = 'En $diffDias días';
    } else {
      diaStr = '${fecha.day}/${fecha.month}';
    }

    final hora =
        '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';
    return '$diaStr · $hora hs';
  }

  String _formatearRango(PuntoInteres evento) {
    if (evento.fechaInicio == null) return 'Fecha a confirmar';
    if (evento.fechaFin == null) return _formatearFecha(evento.fechaInicio);

    final inicio = DateTime.fromMillisecondsSinceEpoch(evento.fechaInicio!);
    final fin = DateTime.fromMillisecondsSinceEpoch(evento.fechaFin!);
    final mismoDia = inicio.year == fin.year &&
        inicio.month == fin.month &&
        inicio.day == fin.day;

    if (mismoDia) {
      final horaInicio =
          '${inicio.hour.toString().padLeft(2, '0')}:${inicio.minute.toString().padLeft(2, '0')}';
      final horaFin =
          '${fin.hour.toString().padLeft(2, '0')}:${fin.minute.toString().padLeft(2, '0')}';
      final diaBase = _formatearFecha(evento.fechaInicio).split(' · ').first;
      return '$diaBase · $horaInicio a $horaFin hs';
    }

    return 'Del ${inicio.day}/${inicio.month} al ${fin.day}/${fin.month}';
  }

  String? _distanciaString(PuntoInteres evento) {
    if (_miUbicacion == null) return null;
    const Distance dist = Distance();
    final m = dist.as(LengthUnit.Meter, _miUbicacion!, evento.punto);
    if (m < 1000) return '${m.toStringAsFixed(0)} m';
    return '${(m / 1000).toStringAsFixed(1)} km';
  }

  void _irAColectivos(PuntoInteres evento) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ColectivosY_Rutas(
          destinoInicial: evento.punto,
          nombreDestino: evento.nombre,
        ),
      ),
    );
  }

  Future<void> _compartirEvento(PuntoInteres evento) async {
    final texto = '🎉 ${evento.nombre}\n'
        '📅 ${_formatearRango(evento)}\n'
        '📍 https://www.google.com/maps/search/?api=1&query=${evento.lat},${evento.lng}\n\n'
        '¡Vamos a juntarnos! (vía Qué Pa Cha en Jujuy)';
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📋 Texto copiado. Pegalo en WhatsApp o donde quieras.'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<void> _editarEvento(PuntoInteres evento) async {
    final editado = await EditorPunto.editarEvento(context, evento);
    if (editado == null) return;
    await _storage.actualizarPunto(editado);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✅ Evento actualizado')),
    );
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
              mostrarLugares: false,
              mostrarEventos: true,
              puntos: _eventoSeleccionado != null ? [_eventoSeleccionado!] : [],
              rutas: const [],
              modoAgregarPunto: false,
            ),
            if (_eventoSeleccionado == null)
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
                      'Tocá un evento de la lista para verlo',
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
                    onTap: () => _mapKey.currentState?.centrarEnMiUbicacion(),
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
              'assets/eventos.jpeg',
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
                          'Eventos en la Ciudad',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_eventoSeleccionado != null)
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () =>
                              setState(() => _eventoSeleccionado = null),
                        ),
                    ],
                  ),
                  const Text(
                    'Agenda cultural, ferias y actividades en Jujuy.',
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
        onChanged: (_) => setState(_actualizarLista),
        style: TextStyle(color: text, fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Buscar evento...',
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
                    setState(_actualizarLista);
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

  Widget _buildFiltros(BuildContext context) {
    final surface = _surface(context);
    final text = _text(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    return SizedBox(
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filtros.length,
        itemBuilder: (context, index) {
          final f = _filtros[index];
          final isSel = _filtroFecha == f['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(f['label']!, style: const TextStyle(fontSize: 12)),
              selected: isSel,
              selectedColor: _primaryViolet,
              backgroundColor: surface,
              side: BorderSide(
                color: isSel ? accent : border,
              ),
              labelStyle: TextStyle(
                color: isSel ? Colors.white : text,
                fontWeight: FontWeight.bold,
              ),
              checkmarkColor: Colors.white,
              onSelected: (_) {
                setState(() {
                  _filtroFecha = f['id']!;
                  _actualizarLista();
                });
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEncabezadoLista(BuildContext context) {
    final muted = _muted(context);
    final accent = _accent(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'PRÓXIMOS EVENTOS',
            style: TextStyle(
              fontSize: 10,
              color: muted,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '${_eventosFiltrados.length} programados',
            style: TextStyle(
              fontSize: 12,
              color: accent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgeEstado(BuildContext context, PuntoInteres evento) {
    final muted = _muted(context);
    final accent = _accent(context);

    if (evento.fechaInicio == null) {
      return _chip('A CONFIRMAR', Colors.grey);
    }
    if (_estaEnVivo(evento)) {
      return _chip('EN VIVO', Colors.redAccent, icon: Icons.fiber_manual_record);
    }
    final inicio = DateTime.fromMillisecondsSinceEpoch(evento.fechaInicio!);
    final soloFecha = DateTime(inicio.year, inicio.month, inicio.day);
    final ahora = DateTime.now();
    final soloHoy = DateTime(ahora.year, ahora.month, ahora.day);
    final diff = soloFecha.difference(soloHoy).inDays;

    if (diff == 0) return _chip('HOY', Colors.green);
    if (diff == 1) return _chip('MAÑANA', Colors.amber.shade800);
    if (diff > 1 && diff <= 7) return _chip('EN $diff DÍAS', accent);
    return _chip('${inicio.day}/${inicio.month}', muted);
  }

  Widget _chip(String txt, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 8, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            txt,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventItem(BuildContext context, PuntoInteres evento) {
    final bg = _bg(context);
    final surface = _surface(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    final isSelected = _eventoSeleccionado?.id == evento.id;
    final vivo = _estaEnVivo(evento);
    final distancia = _distanciaString(evento);

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isSelected) {
            _mapKey.currentState?.moverCamara(evento.punto, 16);
          } else {
            _eventoSeleccionado = evento;
            _mapKey.currentState?.moverCamara(evento.punto, 15);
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 52,
                  decoration: BoxDecoration(
                    color: vivo
                        ? Colors.redAccent.withValues(alpha: 0.14)
                        : bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    evento.icono,
                    color: vivo ? Colors.redAccent : evento.color,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildBadgeEstado(context, evento),
                          const Spacer(),
                          if (distancia != null) ...[
                            Icon(
                              Icons.near_me,
                              size: 11,
                              color: muted,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              distancia,
                              style: TextStyle(
                                fontSize: 10,
                                color: muted,
                              ),
                            ),
                          ],
                          if (_esAdmin) ...[
                            const SizedBox(width: 6),
                            IconButton(
                              icon: Icon(
                                Icons.edit,
                                size: 18,
                                color: accent,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Editar evento',
                              onPressed: () => _editarEvento(evento),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        evento.nombre,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_month,
                            size: 12,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _formatearRango(evento),
                              style: TextStyle(
                                fontSize: 11,
                                color: accent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (evento.descripcion.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                evento.descripcion,
                style: TextStyle(fontSize: 12, color: muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            Divider(color: border, height: 20),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => _irAColectivos(evento),
                  icon: Icon(
                    Icons.directions_bus,
                    size: 15,
                    color: accent,
                  ),
                  label: Text(
                    'Colectivo',
                    style: TextStyle(color: accent, fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    MapLauncher.showAppChooser(
                      context: context,
                      lat: evento.lat,
                      lng: evento.lng,
                      nombreLugar: evento.nombre,
                    );
                  },
                  icon: const Icon(
                    Icons.directions,
                    size: 15,
                    color: Colors.green,
                  ),
                  label: const Text(
                    'Cómo llegar',
                    style: TextStyle(color: Colors.green, fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _compartirEvento(evento),
                  icon: Icon(
                    Icons.share,
                    size: 15,
                    color: accent,
                  ),
                  label: Text(
                    'Compartir',
                    style: TextStyle(color: accent, fontSize: 12),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ],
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
        'Eventos en la Ciudad',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      backgroundColor: maximizado ? surface : Colors.transparent,
      elevation: 0,
      foregroundColor: text,
      actions: [
        if (_eventoSeleccionado != null)
          IconButton(
            icon: Icon(Icons.close, color: text),
            onPressed: () => setState(() => _eventoSeleccionado = null),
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
      bottomNavigationBar: _buildBottomNav(context, 2),
    );
  }

  Widget _buildNormal(BuildContext context) {
    final bg = _bg(context);
    final muted = _muted(context);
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
          _buildFiltros(context),
          const SizedBox(height: 10),
          _buildEncabezadoLista(context),
          const SizedBox(height: 8),
          Expanded(
            child: _eventosFiltrados.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.event_busy,
                            size: 48,
                            color: (dark ? Colors.white : Colors.black)
                                .withValues(alpha: 0.25),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _busquedaCtrl.text.trim().isNotEmpty
                                ? 'No hay eventos que coincidan con "${_busquedaCtrl.text.trim()}"'
                                : _todosLosPuntos
                                        .any((p) => p.categoria == 'evento')
                                    ? 'No hay eventos que coincidan con el filtro'
                                    : 'No hay eventos cargados todavía',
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
                    itemCount: _eventosFiltrados.length,
                    itemBuilder: (context, index) =>
                        _buildEventItem(context, _eventosFiltrados[index]),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(context, 2),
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
        border: Border(top: BorderSide(color: border, width: 0.5)),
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