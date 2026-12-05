import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'map_data.dart';

class MapStorage {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── STREAMS ───

  /// Emite la lista de puntos cada vez que cambia la colección.
  /// Si un documento tiene un JSON inválido, se salta y se loguea;
  /// el resto de los puntos se siguen emitiendo.
  Stream<List<PuntoInteres>> streamPuntos() {
    return _db.collection('puntos').snapshots().map((snapshot) {
      final puntos = <PuntoInteres>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          data['id'] = doc.id;
          puntos.add(PuntoInteres.fromJson(data));
        } catch (e) {
          debugPrint('Error parseando punto ${doc.id}: $e');
        }
      }
      return puntos;
    });
  }

  /// Idem `streamPuntos` pero para rutas.
  Stream<List<RutaColectivo>> streamRutas() {
    return _db.collection('rutas').snapshots().map((snapshot) {
      final rutas = <RutaColectivo>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          data['id'] = doc.id;
          rutas.add(RutaColectivo.fromJson(data));
        } catch (e) {
          debugPrint('Error parseando ruta ${doc.id}: $e');
        }
      }
      return rutas;
    });
  }

  // ─── GUARDAR ───

  /// Devuelve `true` si se guardó, `false` si falló (red, permisos, etc.).
  Future<bool> guardarPunto(PuntoInteres punto) async {
    try {
      final data = punto.toJson();
      data.remove('id');
      await _db.collection('puntos').add(data);
      return true;
    } catch (e) {
      debugPrint('Error guardando punto: $e');
      return false;
    }
  }

  Future<bool> guardarRuta(RutaColectivo ruta) async {
    try {
      final data = ruta.toJson();
      data.remove('id');
      await _db.collection('rutas').add(data);
      return true;
    } catch (e) {
      debugPrint('Error guardando ruta: $e');
      return false;
    }
  }

  /// Guarda muchas rutas de una sola vez (más rápido que N writes individuales).
  /// Devuelve `true` si el batch se escribió completo, `false` si falló.
  Future<bool> guardarRutasBatch(List<RutaColectivo> rutas) async {
    if (rutas.isEmpty) return true;
    try {
      final batch = _db.batch();
      for (final ruta in rutas) {
        final data = ruta.toJson();
        data.remove('id');
        final doc = _db.collection('rutas').doc();
        batch.set(doc, data);
      }
      await batch.commit();
      return true;
    } catch (e) {
      debugPrint('Error en guardarRutasBatch: $e');
      return false;
    }
  }

  // ─── ACTUALIZAR ───

  /// Usa `.update()`, que falla si el documento no existe. Si preferís
  /// que cree el doc si falta, cambiá a `.set(data, SetOptions(merge: true))`.
  Future<bool> actualizarPunto(PuntoInteres punto) async {
    try {
      final data = punto.toJson();
      data.remove('id');
      await _db.collection('puntos').doc(punto.id).update(data);
      return true;
    } catch (e) {
      debugPrint('Error actualizando punto ${punto.id}: $e');
      return false;
    }
  }

  /// Editar una ruta existente. Si `id` está vacío, cae a `guardarRuta`.
  Future<bool> actualizarRuta(RutaColectivo ruta) async {
    if (ruta.id.isEmpty) return guardarRuta(ruta);
    try {
      final data = ruta.toJson();
      data.remove('id');
      await _db
          .collection('rutas')
          .doc(ruta.id)
          .set(data, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Error actualizando ruta ${ruta.id}: $e');
      return false;
    }
  }

  // ─── ELIMINAR ───

  Future<bool> eliminarPunto(String id) async {
    try {
      await _db.collection('puntos').doc(id).delete();
      return true;
    } catch (e) {
      debugPrint('Error eliminando punto $id: $e');
      return false;
    }
  }

  Future<bool> eliminarRuta(String id) async {
    try {
      await _db.collection('rutas').doc(id).delete();
      return true;
    } catch (e) {
      debugPrint('Error eliminando ruta $id: $e');
      return false;
    }
  }
}