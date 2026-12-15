import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../map_data.dart';

class ResenaModal extends StatefulWidget {
  final PuntoInteres lugar;
  final Resena? existente;

  const ResenaModal({super.key, required this.lugar, this.existente});

  @override
  State<ResenaModal> createState() => _ResenaModalState();
}

class _ResenaModalState extends State<ResenaModal> {
  static const Color _bgColor = Color(0xFFF6F5FA);
  static const Color _surfaceColor = Colors.white;
  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _textDark = Color(0xFF1F1D2B);
  static const Color _textMuted = Color(0xFF6E6B7B);

  late final TextEditingController _comentarioCtrl;

  // `maxLength` en el TextField ya limita la entrada y muestra el contador,
  // así que no hace falta un LengthLimitingTextInputFormatter aparte.
  static const int _maxComentario = 200;

  late double _estetica;
  late double _atencion;
  late double _servicios;

  String get _nombreActual {
    final user = FirebaseAuth.instance.currentUser;
    final nombre = user?.displayName?.trim();
    if (nombre != null && nombre.isNotEmpty) return nombre;

    final email = user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'Anónimo';
  }

  @override
  void initState() {
    super.initState();

    if (widget.existente != null) {
      _comentarioCtrl = TextEditingController(
        text: widget.existente!.comentario,
      );
      _estetica = widget.existente!.estetica;
      _atencion = widget.existente!.atencion;
      _servicios = widget.existente!.servicios;
    } else {
      _comentarioCtrl = TextEditingController();
      _estetica = 0;
      _atencion = 0;
      _servicios = 0;
    }
  }

  @override
  void dispose() {
    _comentarioCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    if (_comentarioCtrl.text.trim().isEmpty) {
      _mostrarSnack('Escribí un comentario');
      return;
    }
    if (_estetica == 0 || _atencion == 0 || _servicios == 0) {
      _mostrarSnack('Puntuá las 3 categorías con estrellas');
      return;
    }

    final nuevaResena = Resena(
      usuario: _nombreActual,
      comentario: _comentarioCtrl.text.trim(),
      estetica: _estetica,
      atencion: _atencion,
      servicios: _servicios,
    );

    Navigator.pop(context, nuevaResena);
  }

  void _mostrarSnack(String mensaje) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Widget _buildEstrellas(
    String titulo,
    double valorActual,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            color: _textDark,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: List.generate(5, (index) {
            return IconButton(
              icon: Icon(
                index < valorActual ? Icons.star : Icons.star_border,
                color: Colors.amber,
                size: 28,
              ),
              onPressed: () => onChanged(index + 1.0),
            );
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        left: 16,
        right: 16,
        top: 14,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Text(
              widget.existente != null
                  ? 'Editar tu opinión sobre ${widget.lugar.nombre}'
                  : 'Opinar sobre ${widget.lugar.nombre}',
              style: const TextStyle(
                color: _textDark,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.person,
                  size: 14,
                  color: _textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Comentando como $_nombreActual',
                    style: const TextStyle(
                      color: _textMuted,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            _buildEstrellas(
              'Estética del lugar',
              _estetica,
              (v) => setState(() => _estetica = v),
            ),
            _buildEstrellas(
              'Atención',
              _atencion,
              (v) => setState(() => _atencion = v),
            ),
            _buildEstrellas(
              'Servicios y productos',
              _servicios,
              (v) => setState(() => _servicios = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _comentarioCtrl,
              style: const TextStyle(color: _textDark, fontSize: 14),
              maxLines: 4,
              maxLength: _maxComentario,
              decoration: InputDecoration(
                labelText: 'Dejá tu comentario...',
                labelStyle: const TextStyle(color: _textMuted, fontSize: 13),
                counterStyle: const TextStyle(color: _textMuted, fontSize: 11),
                filled: true,
                fillColor: _bgColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.black12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.black12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _primaryViolet, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _guardar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryViolet,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  widget.existente != null
                      ? 'ACTUALIZAR RESEÑA'
                      : 'PUBLICAR RESEÑA',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}