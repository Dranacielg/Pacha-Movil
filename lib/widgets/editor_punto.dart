import 'dart:async';

import 'package:flutter/material.dart';
import '../map_data.dart';
import '../map_storage.dart';

class EditorPunto {
  // ═══ EDITOR DE EVENTO ═══
  static Future<PuntoInteres?> editarEvento(
    BuildContext context,
    PuntoInteres evento,
  ) {
    return showModalBottomSheet<PuntoInteres>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditorEventoSheet(evento: evento),
    );
  }

  // ═══ EDITOR DE LUGAR ═══
  static Future<PuntoInteres?> editarLugar(
    BuildContext context,
    PuntoInteres lugar,
  ) {
    return showModalBottomSheet<PuntoInteres>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161925),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditorLugarSheet(
        lugar: lugar,
        storage: MapStorage(),   // ⬅️ NUEVO: el sheet se suscribe solo
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// EDITOR DE EVENTO (sin cambios respecto a la versión anterior)
// ═══════════════════════════════════════════════════════════
class _EditorEventoSheet extends StatefulWidget {
  final PuntoInteres evento;
  const _EditorEventoSheet({required this.evento});

  @override
  State<_EditorEventoSheet> createState() => _EditorEventoSheetState();
}

class _EditorEventoSheetState extends State<_EditorEventoSheet> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _descCtrl;
  DateTime? _fechaInicio;
  DateTime? _fechaFin;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.evento.nombre);
    _descCtrl = TextEditingController(text: widget.evento.descripcion);
    _fechaInicio = widget.evento.fechaInicio != null
        ? DateTime.fromMillisecondsSinceEpoch(widget.evento.fechaInicio!)
        : null;
    _fechaFin = widget.evento.fechaFin != null
        ? DateTime.fromMillisecondsSinceEpoch(widget.evento.fechaFin!)
        : null;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final n = _nombreCtrl.text.trim();
    if (n.isEmpty) return;
    Navigator.pop(
      context,
      PuntoInteres(
        id: widget.evento.id,
        nombre: n,
        descripcion: _descCtrl.text.trim(),
        lat: widget.evento.lat,
        lng: widget.evento.lng,
        iconoCode: widget.evento.iconoCode,
        colorValue: widget.evento.colorValue,
        categoria: widget.evento.categoria,
        categoriaLugar: widget.evento.categoriaLugar,
        horarios: widget.evento.horarios,
        resenas: widget.evento.resenas,
        fechaInicio: _fechaInicio?.millisecondsSinceEpoch,
        fechaFin: _fechaFin?.millisecondsSinceEpoch,
      ),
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
            Row(
              children: [
                const Text(
                  'Editar Evento',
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
            const SizedBox(height: 10),
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nombre del evento',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: 20),
            const Text(
              'Fecha de inicio',
              style: TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            _buildFechaPicker(
              context: context,
              fecha: _fechaInicio,
              onPick: (f) => setState(() => _fechaInicio = f),
              onClear: () => setState(() => _fechaInicio = null),
            ),
            const SizedBox(height: 16),
            const Text(
              'Fecha de fin (opcional)',
              style: TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            _buildFechaPicker(
              context: context,
              fecha: _fechaFin,
              onPick: (f) => setState(() => _fechaFin = f),
              onClear: () => setState(() => _fechaFin = null),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _guardar,
                icon: const Icon(Icons.save),
                label: const Text(
                  'GUARDAR CAMBIOS',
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

// ═══════════════════════════════════════════════════════════
// EDITOR DE LUGAR — con dropdown DINÁMICO de categorías
// ═══════════════════════════════════════════════════════════
class _EditorLugarSheet extends StatefulWidget {
  final PuntoInteres lugar;
  final MapStorage storage;

  const _EditorLugarSheet({
    required this.lugar,
    required this.storage,
  });

  @override
  State<_EditorLugarSheet> createState() => _EditorLugarSheetState();
}

class _EditorLugarSheetState extends State<_EditorLugarSheet> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _descCtrl;
  late String _categoriaLugar;
  late List<HorarioAtencion> _horarios;
  late List<Resena> _resenas;

  // ⬇️ NUEVO: stream de categorías
  List<CategoriaLugar> _categorias = [];
  StreamSubscription? _subCategorias;

  // Fallback para que el dropdown tenga algo mientras carga
  List<CategoriaLugar> get _categoriasParaUI =>
      _categorias.isNotEmpty ? _categorias : CategoriasDefault.lista;

  // ¿La categoría actual del lugar existe en la colección?
  bool get _categoriaActualExiste =>
      _categoriasParaUI.any((c) => c.id == _categoriaLugar);

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.lugar.nombre);
    _descCtrl = TextEditingController(text: widget.lugar.descripcion);
    _categoriaLugar = widget.lugar.categoriaLugar.isEmpty
        ? 'gastronomia'
        : widget.lugar.categoriaLugar;
    _horarios = List.from(widget.lugar.horarios);
    _resenas = List.from(widget.lugar.resenas);

    // Inicializar default si hace falta y suscribirse al stream
    widget.storage.inicializarCategoriasDefault();
    _subCategorias = widget.storage.streamCategorias().listen(
      (data) {
        if (!mounted) return;
        setState(() => _categorias = data);
      },
      onError: (e) {
        debugPrint('Error streamCategorias en editor: $e');
      },
    );
  }

  @override
  void dispose() {
    _subCategorias?.cancel();
    _nombreCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final n = _nombreCtrl.text.trim();
    if (n.isEmpty) return;
    Navigator.pop(
      context,
      PuntoInteres(
        id: widget.lugar.id,
        nombre: n,
        descripcion: _descCtrl.text.trim(),
        lat: widget.lugar.lat,
        lng: widget.lugar.lng,
        iconoCode: widget.lugar.iconoCode,
        colorValue: widget.lugar.colorValue,
        categoria: widget.lugar.categoria,
        categoriaLugar: _categoriaLugar,
        horarios: _horarios,
        resenas: _resenas,
        fechaInicio: widget.lugar.fechaInicio,
        fechaFin: widget.lugar.fechaFin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Construimos los items del dropdown.
    // Si la categoría actual no existe, la agregamos como "fantasma"
    // al inicio para que el dropdown no crashee.
    final items = <DropdownMenuItem<String>>[];
    if (!_categoriaActualExiste && _categoriaLugar.isNotEmpty) {
      items.add(
        DropdownMenuItem<String>(
          value: _categoriaLugar,
          child: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.orangeAccent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$_categoriaLugar (categoría eliminada)',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.orangeAccent,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }
    for (final cat in _categoriasParaUI) {
      items.add(
        DropdownMenuItem<String>(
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
      );
    }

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
                  'Editar Lugar',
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
            const SizedBox(height: 10),
            TextField(
              controller: _nombreCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Nombre del lugar',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: 16),

            // ⬇️ CAMBIO: dropdown DINÁMICO de categorías
            DropdownButtonFormField<String>(
              initialValue: _categoriaLugar,
              dropdownColor: const Color(0xFF1E2235),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Tipo de lugar'),
              items: items,
              onChanged: (v) {
                if (v == null) return;
                setState(() => _categoriaLugar = v);
              },
            ),

            // ⬇️ NUEVO: aviso si la categoría original fue eliminada
            if (!_categoriaActualExiste && _categoriaLugar.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orangeAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.orangeAccent.withValues(alpha: 0.4),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orangeAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'La categoría "$_categoriaLugar" ya no existe. '
                        'Elegí una nueva para actualizar el lugar.',
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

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
                  onPressed: () async {
                    final h = await _agregarHorario(context);
                    if (h == null || !mounted) return;
                    setState(() => _horarios.add(h));
                  },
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
            if (_horarios.isEmpty)
              const Text(
                'Sin horarios cargados',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ..._horarios.map(
              (h) => ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  '${h.dia}: ${h.apertura} - ${h.cierre}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete,
                    color: Colors.redAccent,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _horarios.remove(h)),
                ),
              ),
            ),

            // ═══ RESEÑAS ═══
            if (_resenas.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(Icons.star, color: Colors.amber, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'RESEÑAS (${_resenas.length})',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Tocá la papelera para eliminar una reseña. Se aplica al guardar.',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(height: 10),
              ..._resenas.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E2235),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: const Color(0xFF2E334D),
                            child: Text(
                              r.usuario.isNotEmpty
                                  ? r.usuario[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                color: Color(0xFFFF7F6C),
                                fontSize: 11,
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
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.star,
                                      color: Colors.amber,
                                      size: 11,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      r.promedio.toStringAsFixed(1),
                                      style: const TextStyle(
                                        color: Colors.amber,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete,
                              color: Colors.redAccent,
                              size: 18,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Eliminar esta reseña',
                            onPressed: () =>
                                setState(() => _resenas.remove(r)),
                          ),
                        ],
                      ),
                      if (r.comentario.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          r.comentario,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.3,
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: _guardar,
                icon: const Icon(Icons.save),
                label: const Text(
                  'GUARDAR CAMBIOS',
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

// ═══════════════════════════════════════════════════════════
// HELPERS COMPARTIDOS
// ═══════════════════════════════════════════════════════════
Widget _buildFechaPicker({
  required BuildContext context,
  required DateTime? fecha,
  required ValueChanged<DateTime> onPick,
  required VoidCallback onClear,
}) {
  return Row(
    children: [
      Expanded(
        child: ElevatedButton.icon(
          onPressed: () async {
            final hoy = DateTime.now();
            final base = fecha ?? hoy;
            final d = await showDatePicker(
              context: context,
              initialDate: base,
              firstDate: DateTime(hoy.year - 1),
              lastDate: DateTime(hoy.year + 2),
            );
            if (d == null) return;
            if (!context.mounted) return;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(base),
            );
            if (t == null) return;
            onPick(DateTime(d.year, d.month, d.day, t.hour, t.minute));
          },
          icon: const Icon(Icons.calendar_today, size: 16),
          label: Text(
            fecha == null
                ? 'Sin fecha'
                : '${fecha.day}/${fecha.month}/${fecha.year} · '
                    '${fecha.hour.toString().padLeft(2, '0')}:'
                    '${fecha.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 12),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2E334D),
          ),
        ),
      ),
      if (fecha != null) ...[
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.clear, color: Colors.redAccent, size: 20),
          onPressed: onClear,
        ),
      ],
    ],
  );
}

Future<HorarioAtencion?> _agregarHorario(BuildContext context) async {
  var dia = 'Lunes';
  TimeOfDay? ap, ci;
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
              initialValue: dia,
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
                setS(() => dia = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: const TimeOfDay(hour: 8, minute: 0),
                      );
                      if (t != null) setS(() => ap = t);
                    },
                    child: Text(
                      ap == null ? 'Apertura' : 'Abre: ${ap!.format(ctx)}',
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
                      if (t != null) setS(() => ci = t);
                    },
                    child: Text(
                      ci == null ? 'Cierre' : 'Cierra: ${ci!.format(ctx)}',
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
              if (ap != null && ci != null) {
                Navigator.pop(
                  ctx,
                  HorarioAtencion(
                    dia: dia,
                    apertura: ap!.format(ctx),
                    cierre: ci!.format(ctx),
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