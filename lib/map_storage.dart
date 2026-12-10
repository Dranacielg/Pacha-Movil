import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'map_data.dart';

class MapStorage {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── STREAMS ───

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

  // ═══════════════════════════════════════════════════════════
  // CATEGORÍAS DE LUGAR
  // ═══════════════════════════════════════════════════════════

  Stream<List<CategoriaLugar>> streamCategorias() {
    return _db.collection('categorias').snapshots().map((snapshot) {
      final categorias = <CategoriaLugar>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          data['id'] = doc.id;
          categorias.add(CategoriaLugar.fromJson(data));
        } catch (e) {
          debugPrint('Error parseando categoría ${doc.id}: $e');
        }
      }
      return categorias;
    });
  }

  Future<bool> inicializarCategoriasDefault() async {
    try {
      final snapshot = await _db.collection('categorias').limit(1).get();
      if (snapshot.docs.isNotEmpty) {
        return true;
      }

      final batch = _db.batch();
      for (final cat in CategoriasDefault.lista) {
        final data = cat.toJson();
        data.remove('id');
        batch.set(_db.collection('categorias').doc(cat.id), data);
      }
      await batch.commit();
      debugPrint('✅ Categorías default inicializadas (5)');
      return true;
    } catch (e) {
      debugPrint('Error inicializando categorías default: $e');
      return false;
    }
  }

  Future<bool> guardarCategoria(CategoriaLugar categoria) async {
    if (categoria.id.isEmpty) {
      debugPrint('guardarCategoria: id vacío, no se guarda');
      return false;
    }
    try {
      final data = categoria.toJson();
      data.remove('id');
      await _db.collection('categorias').doc(categoria.id).set(data);
      return true;
    } catch (e) {
      debugPrint('Error guardando categoría ${categoria.id}: $e');
      return false;
    }
  }

  Future<bool> actualizarCategoria(CategoriaLugar categoria) async {
    if (categoria.id.isEmpty) {
      debugPrint('actualizarCategoria: id vacío, no se actualiza');
      return false;
    }
    try {
      final data = categoria.toJson();
      data.remove('id');
      await _db
          .collection('categorias')
          .doc(categoria.id)
          .set(data, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Error actualizando categoría ${categoria.id}: $e');
      return false;
    }
  }

  Future<bool> existeCategoria(String id) async {
    if (id.isEmpty) return false;
    try {
      final doc = await _db.collection('categorias').doc(id).get();
      return doc.exists;
    } catch (e) {
      debugPrint('Error verificando categoría $id: $e');
      return true;
    }
  }

  // ═══════════════════════════════════════════════════════════
  // FASE 2: ELIMINAR CON CASCADA + RESTAURAR DEFAULT
  // ═══════════════════════════════════════════════════════════

  /// Elimina una categoría y TODOS los puntos con `categoria == 'lugar'`
  /// y `categoriaLugar == idCategoria`. Las reseñas están dentro del
  /// documento del punto, así que se van con él.
  ///
  /// Usa un batch atómico: o se borra todo, o no se borra nada.
  /// Si el doc de la categoría no existe en Firestore, la operación
  /// igual borra los puntos y devuelve `true`.
  Future<bool> eliminarCategoriaConCascada(String idCategoria) async {
    if (idCategoria.isEmpty) return false;
    try {
      final query = await _db
          .collection('puntos')
          .where('categoria', isEqualTo: 'lugar')
          .where('categoriaLugar', isEqualTo: idCategoria)
          .get();

      final batch = _db.batch();
      for (final doc in query.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(_db.collection('categorias').doc(idCategoria));
      await batch.commit();
      debugPrint(
        'Categoría $idCategoria eliminada con ${query.docs.length} lugares',
      );
      return true;
    } catch (e) {
      debugPrint('Error eliminando categoría con cascada $idCategoria: $e');
      return false;
    }
  }

  /// Restaura las categorías default que falten. NO toca las custom ni
  /// los puntos existentes. Si todas las default ya existen, no hace nada.
  Future<bool> restaurarCategoriasDefault() async {
    try {
      final snapshot = await _db.collection('categorias').get();
      final existentes = snapshot.docs.map((d) => d.id).toSet();
      final faltantes = CategoriasDefault.lista
          .where((c) => !existentes.contains(c.id))
          .toList();

      if (faltantes.isEmpty) {
        debugPrint('No hay categorías default para restaurar');
        return true;
      }

      final batch = _db.batch();
      for (final cat in faltantes) {
        final data = cat.toJson();
        data.remove('id');
        batch.set(_db.collection('categorias').doc(cat.id), data);
      }
      await batch.commit();
      debugPrint('Restauradas ${faltantes.length} categorías default');
      return true;
    } catch (e) {
      debugPrint('Error restaurando categorías default: $e');
      return false;
    }
  }
}