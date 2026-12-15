import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

// ─── CLASE HORARIO ───
class HorarioAtencion {
  final String dia;
  final String apertura;
  final String cierre;

  HorarioAtencion({
    required this.dia,
    required this.apertura,
    required this.cierre,
  });

  Map<String, dynamic> toJson() => {
        'dia': dia,
        'apertura': apertura,
        'cierre': cierre,
      };

  factory HorarioAtencion.fromJson(Map<String, dynamic> json) => HorarioAtencion(
        dia: json['dia'],
        apertura: json['apertura'],
        cierre: json['cierre'],
      );
}

// ─── CLASE RESEÑA ───
class Resena {
  final String usuario;
  final String usuarioId;
  final String comentario;
  final double estetica;
  final double atencion;
  final double servicios;
  final int? fecha;

  Resena({
    required this.usuario,
    this.usuarioId = '',
    required this.comentario,
    required this.estetica,
    required this.atencion,
    required this.servicios,
    this.fecha,
  });

  double get promedio => (estetica + atencion + servicios) / 3;

  Map<String, dynamic> toJson() => {
        'usuario': usuario,
        'usuarioId': usuarioId,
        'comentario': comentario,
        'estetica': estetica,
        'atencion': atencion,
        'servicios': servicios,
        'fecha': fecha,
      };

  factory Resena.fromJson(Map<String, dynamic> json) => Resena(
        usuario: json['usuario'],
        usuarioId: json['usuarioId'] ?? '',
        comentario: json['comentario'],
        estetica: (json['estetica'] as num).toDouble(),
        atencion: (json['atencion'] as num).toDouble(),
        servicios: (json['servicios'] as num).toDouble(),
        fecha: (json['fecha'] as num?)?.toInt(),
      );
}

// ─── CLASE PUNTO INTERES ───
class PuntoInteres {
  final String id;
  final String nombre;
  final String descripcion;
  final double lat;
  final double lng;
  final int iconoCode;
  final int colorValue;
  final String categoria;
  final String categoriaLugar;
  final List<HorarioAtencion> horarios;
  final List<Resena> resenas;
  final int? fechaInicio;
  final int? fechaFin;

  PuntoInteres({
    required this.id,
    required this.nombre,
    this.descripcion = '',
    required this.lat,
    required this.lng,
    required this.iconoCode,
    required this.colorValue,
    required this.categoria,
    this.categoriaLugar = '',
    this.horarios = const [],
    this.resenas = const [],
    this.fechaInicio,
    this.fechaFin,
  });

  LatLng get punto => LatLng(lat, lng);
  IconData get icono => IconData(iconoCode, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);

  double get puntuacionPromedio {
    if (resenas.isEmpty) return 0.0;
    double suma = resenas.fold(0, (prev, resena) => prev + resena.promedio);
    return suma / resenas.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'descripcion': descripcion,
        'lat': lat,
        'lng': lng,
        'iconoCode': iconoCode,
        'colorValue': colorValue,
        'categoria': categoria,
        'categoriaLugar': categoriaLugar,
        'horarios': horarios.map((h) => h.toJson()).toList(),
        'resenas': resenas.map((r) => r.toJson()).toList(),
        'fechaInicio': fechaInicio,
        'fechaFin': fechaFin,
      };

  factory PuntoInteres.fromJson(Map<String, dynamic> json) => PuntoInteres(
        id: json['id'],
        nombre: json['nombre'],
        descripcion: json['descripcion'] ?? '',
        lat: json['lat'],
        lng: json['lng'],
        iconoCode: json['iconoCode'],
        colorValue: json['colorValue'],
        categoria: json['categoria'] ?? 'lugar',
        categoriaLugar: json['categoriaLugar'] ?? '',
        horarios: json['horarios'] != null
            ? (json['horarios'] as List)
                .map((h) => HorarioAtencion.fromJson(h))
                .toList()
            : [],
        resenas: json['resenas'] != null
            ? (json['resenas'] as List)
                .map((r) => Resena.fromJson(r))
                .toList()
            : [],
        fechaInicio: json['fechaInicio'],
        fechaFin: json['fechaFin'],
      );
}

// ─── CLASE RUTA COLECTIVO ───
class RutaColectivo {
  final String id;
  final String nombre;
  final List<LatLng> puntosTrazo;
  final List<LatLng> paradas;
  final int colorValue;
  final String categoriaRuta;
  final String empresa;

  final int? indiceInicio;
  final int? indiceRetorno;

  RutaColectivo({
    required this.id,
    required this.nombre,
    required this.puntosTrazo,
    required this.paradas,
    required this.colorValue,
    required this.categoriaRuta,
    this.empresa = '',
    this.indiceInicio,
    this.indiceRetorno,
  });

  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'colorValue': colorValue,
        'categoriaRuta': categoriaRuta,
        'empresa': empresa,
        'indiceInicio': indiceInicio,
        'indiceRetorno': indiceRetorno,
        'puntosTrazo': puntosTrazo
            .map((p) => {'lat': p.latitude, 'lng': p.longitude})
            .toList(),
        'paradas': paradas
            .map((p) => {'lat': p.latitude, 'lng': p.longitude})
            .toList(),
      };

  factory RutaColectivo.fromJson(Map<String, dynamic> json) => RutaColectivo(
        id: json['id'],
        nombre: json['nombre'],
        colorValue: json['colorValue'],
        categoriaRuta: json['categoriaRuta'] ?? 'urbano',
        empresa: json['empresa'] ?? '',
        indiceInicio: (json['indiceInicio'] as num?)?.toInt(),
        indiceRetorno: (json['indiceRetorno'] as num?)?.toInt(),
        puntosTrazo: (json['puntosTrazo'] as List)
            .map((p) => LatLng(p['lat'], p['lng']))
            .toList(),
        paradas: (json['paradas'] as List)
            .map((p) => LatLng(p['lat'], p['lng']))
            .toList(),
      );

  RutaColectivo copyWith({
    String? id,
    String? nombre,
    List<LatLng>? puntosTrazo,
    List<LatLng>? paradas,
    int? colorValue,
    String? categoriaRuta,
    String? empresa,
    int? indiceInicio,
    int? indiceRetorno,
    bool clearIndiceInicio = false,
    bool clearIndiceRetorno = false,
  }) {
    return RutaColectivo(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      puntosTrazo: puntosTrazo ?? this.puntosTrazo,
      paradas: paradas ?? this.paradas,
      colorValue: colorValue ?? this.colorValue,
      categoriaRuta: categoriaRuta ?? this.categoriaRuta,
      empresa: empresa ?? this.empresa,
      indiceInicio: clearIndiceInicio
          ? null
          : (indiceInicio ?? this.indiceInicio),
      indiceRetorno: clearIndiceRetorno
          ? null
          : (indiceRetorno ?? this.indiceRetorno),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// CATEGORÍAS DE LUGAR (NUEVO)
// ═══════════════════════════════════════════════════════════════

// ─── CLASE CATEGORÍA DE LUGAR ───
class CategoriaLugar {
  final String id;          // slug: 'gastronomia', 'hospitales'
  final String nombre;      // nombre visible: 'Gastronomía', 'Hospitales'
  final String descripcion; // breve descripción
  final int iconoCode;
  final int colorValue;
  final bool permiteResenas;
  final bool esDefault;     // para el botón "Restaurar default" (Fase 2)

  CategoriaLugar({
    required this.id,
    required this.nombre,
    this.descripcion = '',
    required this.iconoCode,
    required this.colorValue,
    this.permiteResenas = true,   // ← categorías nuevas arrancan con reseñas
    this.esDefault = false,
  });

  IconData get icono => IconData(iconoCode, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'descripcion': descripcion,
        'iconoCode': iconoCode,
        'colorValue': colorValue,
        'permiteResenas': permiteResenas,
        'esDefault': esDefault,
      };

  factory CategoriaLugar.fromJson(Map<String, dynamic> json) => CategoriaLugar(
        id: json['id'] ?? '',
        nombre: json['nombre'] ?? '',
        descripcion: json['descripcion'] ?? '',
        iconoCode: json['iconoCode'] ?? Icons.place.codePoint,
        colorValue: json['colorValue'] ?? 0xFF2196F3,
        permiteResenas: json['permiteResenas'] ?? true,  // ← default true
        esDefault: json['esDefault'] ?? false,
      );

  CategoriaLugar copyWith({
    String? id,
    String? nombre,
    String? descripcion,
    int? iconoCode,
    int? colorValue,
    bool? permiteResenas,
    bool? esDefault,
  }) {
    return CategoriaLugar(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      iconoCode: iconoCode ?? this.iconoCode,
      colorValue: colorValue ?? this.colorValue,
      permiteResenas: permiteResenas ?? this.permiteResenas,
      esDefault: esDefault ?? this.esDefault,
    );
  }
}

// ─── LISTA DE CATEGORÍAS DEFAULT ───
// Se crean automáticamente la primera vez que arranca el admin,
// SOLO si la colección "categorias" de Firestore está vacía.
// NO se sobreescriben si ya existen.
class CategoriasDefault {
  static List<CategoriaLugar> get lista => [
        CategoriaLugar(
          id: 'gastronomia',
          nombre: 'Gastronomía',
          descripcion: 'Restaurantes, bares, cafeterías y locales de comida.',
          iconoCode: Icons.restaurant.codePoint,
          colorValue: 0xFFFF7F6C,
          permiteResenas: true,
          esDefault: true,
        ),
        CategoriaLugar(
          id: 'recreacion',
          nombre: 'Recreación',
          descripcion: 'Parques, plazas y espacios al aire libre.',
          iconoCode: Icons.park.codePoint,
          colorValue: 0xFF4CAF50,
          permiteResenas: false,
          esDefault: true,
        ),
        CategoriaLugar(
          id: 'deportes',
          nombre: 'Deportes',
          descripcion: 'Canchas, gimnasios y centros deportivos.',
          iconoCode: Icons.pool.codePoint,
          colorValue: 0xFF2196F3,
          permiteResenas: false,
          esDefault: true,
        ),
        CategoriaLugar(
          id: 'cultura',
          nombre: 'Cultura',
          descripcion: 'Museos, teatros y centros culturales.',
          iconoCode: Icons.theaters.codePoint,
          colorValue: 0xFF9C27B0,
          permiteResenas: true,
          esDefault: true,
        ),
        CategoriaLugar(
          id: 'compras',
          nombre: 'Compras',
          descripcion: 'Shoppings, ferias y locales comerciales.',
          iconoCode: Icons.shopping_bag.codePoint,
          colorValue: 0xFFFFC107,
          permiteResenas: true,
          esDefault: true,
        ),
      ];
}

// ─── ÍCONOS DISPONIBLES PARA CATEGORÍAS NUEVAS ───
class IconosCategoria {
  static const List<IconData> disponibles = [
    Icons.restaurant,
    Icons.local_cafe,
    Icons.local_bar,
    Icons.park,
    Icons.pool,
    Icons.fitness_center,
    Icons.sports_soccer,
    Icons.theaters,
    Icons.museum,
    Icons.church,
    Icons.local_hospital,
    Icons.local_pharmacy,
    Icons.local_police,
    Icons.local_fire_department,
    Icons.school,
    Icons.local_library,
    Icons.shopping_bag,
    Icons.local_gas_station,
    Icons.local_atm,
    Icons.place,
  ];
}

// ─── COLORES DISPONIBLES PARA CATEGORÍAS NUEVAS ───
class ColoresCategoria {
  static const List<int> disponibles = [
    0xFFFF7F6C, // coral
    0xFF4CAF50, // verde
    0xFF2196F3, // azul
    0xFF9C27B0, // violeta
    0xFFFFC107, // ámbar
    0xFF00BCD4, // cyan
    0xFFE91E63, // rosa
    0xFF795548, // marrón
  ];
}