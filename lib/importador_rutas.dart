import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'map_data.dart';
import 'map_storage.dart';

class ImportResultado {
  final int importadas;
  final int reemplazadas;
  final int errores;

  ImportResultado({
    required this.importadas,
    required this.reemplazadas,
    required this.errores,
  });

  @override
  String toString() =>
      '✅ $importadas líneas importadas · '
      '♻️ $reemplazadas anteriores reemplazadas · '
      '⚠️ $errores errores';
}

class ImportadorRutas {
  /// Importa el JSON agrupando por `linea` (ida + vuelta en una sola ruta).
  /// Corrige trazados invertidos y encadena MultiLineStrings.
  static Future<ImportResultado> importarDesdeAsset(
    MapStorage storage, {
    String assetPath = 'assets/rutas_colectivos_jujuy.json',
    double espaciadoParadasMetros = 400,
    bool reemplazar = true,
  }) async {
    final jsonStr = await rootBundle.loadString(assetPath);
    final data = jsonDecode(jsonStr) as Map<String, dynamic>;
    final rutasJson = data['rutas'] as List<dynamic>;

    // 1. Recolectar líneas presentes en el JSON
    final lineasEnJson = <String>{};
    for (final r in rutasJson) {
      final linea = (r['linea'] as String? ?? '').trim();
      if (linea.isNotEmpty) lineasEnJson.add(linea);
    }

    // 2. Borrar rutas existentes con ese número de línea
    var eliminadas = 0;
    if (reemplazar) {
      try {
        final existentes = await storage.streamRutas().first;
        for (final existente in existentes) {
          if (_nombreCoincideConLinea(existente.nombre, lineasEnJson)) {
            await storage.eliminarRuta(existente.id);
            eliminadas++;
          }
        }
      } catch (e) {
        debugPrint('Error al borrar rutas previas: $e');
      }
    }

    // 3. Construir rutas mergeadas con correcciones
    var importadas = 0;
    var errores = 0;
    final aSubir = <RutaColectivo>[];
    const Distance dist = Distance();

    for (final rutaJson in rutasJson) {
      try {
        final linea = (rutaJson['linea'] as String? ?? '').trim();
        if (linea.isEmpty) {
          errores++;
          continue;
        }

        final empresa = (rutaJson['empresa'] as String? ?? '').trim();
        final colorHex = rutaJson['color'] as String?;
        final trazados = rutaJson['trazados'] as List<dynamic>? ?? [];
        if (trazados.isEmpty) {
          errores++;
          continue;
        }

        final puntosTrazo = <LatLng>[];
        final paradas = <LatLng>[];
        String? origen;
        String? destino;

        for (final t in trazados) {
          final tipoGeom = t['tipo_geometria'] as String? ?? 'LineString';
          final coords = t['coordenadas'] as List<dynamic>;
          var puntos = _extraerPuntos(coords, tipoGeom);
          if (puntos.length < 2) continue;

          // FIX 1: Detectar y corregir trazado invertido.
          // Si el ÚLTIMO punto del trazado actual está más cerca del ÚLTIMO
          // punto acumulado que del PRIMERO, hay que invertir el trazado.
          if (puntosTrazo.isNotEmpty) {
            final finAnterior = puntosTrazo.last;
            final dInicio =
                dist.as(LengthUnit.Meter, finAnterior, puntos.first);
            final dFinal =
                dist.as(LengthUnit.Meter, finAnterior, puntos.last);
            if (dFinal < dInicio) {
              puntos = puntos.reversed.toList();
              debugPrint('Línea $linea: trazado invertido corregido');
            }
          }

          puntosTrazo.addAll(puntos);
          paradas.addAll(
            _samplearParadas(
              puntos,
              espaciadoMetros: espaciadoParadasMetros,
            ),
          );

          origen ??= t['origen'] as String?;
          destino ??= t['destino'] as String?;
        }

        if (puntosTrazo.isEmpty) {
          errores++;
          continue;
        }

        final categoriaRuta = empresa.toLowerCase().contains('santa ana')
            ? 'santa_ana'
            : 'urbano';
        final colorValue =
            _parseHexColor(colorHex) ?? _colorPorCategoria(categoriaRuta);
        final nombre = (origen != null &&
                destino != null &&
                origen.isNotEmpty &&
                destino.isNotEmpty)
            ? 'Línea $linea: $origen ↔ $destino'
            : 'Línea $linea';

        aSubir.add(
          RutaColectivo(
            id: '',
            nombre: nombre,
            puntosTrazo: puntosTrazo,
            paradas: paradas,
            colorValue: colorValue,
            categoriaRuta: categoriaRuta,
            empresa: empresa,
          ),
        );
        importadas++;
      } catch (e) {
        debugPrint('Error importando línea: $e');
        errores++;
      }
    }

    try {
      await storage.guardarRutasBatch(aSubir);
    } catch (e) {
      debugPrint('Error al guardar rutas en batch: $e');
      errores += aSubir.length;
      importadas = 0;
    }

    return ImportResultado(
      importadas: importadas,
      reemplazadas: eliminadas,
      errores: errores,
    );
  }

  /// Comprueba si un nombre de ruta existente corresponde a una de las líneas
  /// del JSON. Compara solo por número de línea (con límites estrictos) para
  /// evitar que "Línea 1" matchee con "Línea 10".
  static bool _nombreCoincideConLinea(
    String nombre,
    Iterable<String> lineas,
  ) {
    // Acepta "Línea N", "Línea N: ...", "Línea N ..." pero exige que
    // el número de línea esté seguido por ":", " " o fin de string.
    for (final linea in lineas) {
      final pattern = RegExp(
        r'^Línea ' + RegExp.escape(linea) + r'(\s*:|\s+|$)',
      );
      if (pattern.hasMatch(nombre)) return true;
    }
    return false;
  }

  // ─── Extraer puntos de cualquier geometría ───
  static List<LatLng> _extraerPuntos(
    List<dynamic> coordsRaw,
    String tipoGeom,
  ) {
    if (tipoGeom == 'MultiLineString') {
      final segmentos = coordsRaw.map<List<LatLng>>((seg) {
        return (seg as List<dynamic>).map<LatLng>((c) {
          final l = c as List<dynamic>;
          return LatLng(
            (l[1] as num).toDouble(),
            (l[0] as num).toDouble(),
          );
        }).toList();
      }).toList();

      // FIX 2: Filtrar segmentos que son loops cerrados (inicio ≈ final)
      // o demasiado cortos (típicos artefactos de OSM).
      const Distance d = Distance();
      final utiles = segmentos.where((s) {
        if (s.length < 5) return false;
        final gap = d.as(LengthUnit.Meter, s.first, s.last);
        return gap > 100; // loops cerrados tienen gap ≈ 0
      }).toList();

      if (utiles.isEmpty) {
        // Si todo era loop, devolvemos el más largo igual.
        segmentos.sort((a, b) => b.length.compareTo(a.length));
        return segmentos.isNotEmpty ? segmentos.first : [];
      }
      if (utiles.length == 1) return utiles.first;

      // FIX 3: Encadenar los segmentos útiles greedy por proximidad.
      return _encadenarSegmentos(utiles);
    }

    // LineString simple: tal cual.
    return coordsRaw.map<LatLng>((c) {
      final l = c as List<dynamic>;
      return LatLng(
        (l[1] as num).toDouble(),
        (l[0] as num).toDouble(),
      );
    }).toList();
  }

  // ─── Encadenar segmentos greedy ───
  static List<LatLng> _encadenarSegmentos(List<List<LatLng>> segmentos) {
    const Distance d = Distance();
    final restantes = List<List<LatLng>>.from(segmentos);

    // Empezar por el más largo (suele ser el tramo principal).
    restantes.sort((a, b) => b.length.compareTo(a.length));
    final resultado = <LatLng>[];
    resultado.addAll(restantes.removeAt(0));

    while (restantes.isNotEmpty) {
      final finActual = resultado.last;
      var bestIdx = -1;
      var invertir = false;
      var bestDist = double.infinity;

      for (var i = 0; i < restantes.length; i++) {
        final seg = restantes[i];
        final dInicio = d.as(LengthUnit.Meter, finActual, seg.first);
        final dFinal = d.as(LengthUnit.Meter, finActual, seg.last);
        if (dInicio < bestDist) {
          bestDist = dInicio;
          bestIdx = i;
          invertir = false;
        }
        if (dFinal < bestDist) {
          bestDist = dFinal;
          bestIdx = i;
          invertir = true;
        }
      }

      // Si el segmento más cercano está a más de 500m, no vale la pena.
      if (bestIdx == -1 || bestDist > 500) break;

      final seg = restantes.removeAt(bestIdx);
      resultado.addAll(invertir ? seg.reversed : seg);
    }

    return resultado;
  }

  // ─── Samplear paradas cada N metros ───
  static List<LatLng> _samplearParadas(
    List<LatLng> puntos, {
    double espaciadoMetros = 400,
  }) {
    if (puntos.length < 2) return List.from(puntos);
    const Distance dist = Distance();
    final paradas = <LatLng>[puntos.first];
    var acumulado = 0.0;
    for (var i = 1; i < puntos.length; i++) {
      acumulado += dist.as(LengthUnit.Meter, puntos[i - 1], puntos[i]);
      if (acumulado >= espaciadoMetros) {
        paradas.add(puntos[i]);
        acumulado = 0.0;
      }
    }
    final last = paradas.last;
    final fin = puntos.last;
    if (last.latitude != fin.latitude ||
        last.longitude != fin.longitude) {
      paradas.add(fin);
    }
    return paradas;
  }

  /// Parsea un color hex. Acepta:
  /// - `#RGB`     → expande a `#RRGGBB` con alpha FF
  /// - `#RRGGBB`  → agrega alpha FF
  /// - `#AARRGGBB` → lo deja tal cual (formato Flutter)
  /// - `#RRGGBBAA` → reordena a `#AARRGGBB`
  static int? _parseHexColor(String? hex) {
    if (hex == null) return null;
    var clean = hex.trim();
    if (!clean.startsWith('#')) return null;
    clean = clean.substring(1);

    // #RGB → #RRGGBB
    if (clean.length == 3) {
      clean = clean.split('').map((c) => '$c$c').join();
    }
    // #RGBA → #RRGGBBAA
    if (clean.length == 4) {
      clean = clean.split('').map((c) => '$c$c').join();
    }

    if (clean.length == 6) {
      // RRGGBB → AARRGGBB
      try {
        return int.parse('FF$clean', radix: 16);
      } catch (_) {
        return null;
      }
    }

    if (clean.length == 8) {
      // Puede ser AARRGGBB (Flutter) o RRGGBBAA (CSS).
      // Si el último byte es FF y el primero no, es RRGGBBAA.
      try {
        final parsed = int.parse(clean, radix: 16);
        final firstByte = (parsed >> 24) & 0xFF;
        final lastByte = parsed & 0xFF;
        if (lastByte == 0xFF && firstByte != 0xFF) {
          // RRGGBBAA → AARRGGBB
          final r = (parsed >> 24) & 0xFF;
          final g = (parsed >> 16) & 0xFF;
          final b = (parsed >> 8) & 0xFF;
          final a = parsed & 0xFF;
          return (a << 24) | (r << 16) | (g << 8) | b;
        }
        return parsed;
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  static int _colorPorCategoria(String cat) {
    return cat == 'santa_ana'
        ? const Color(0xFFF0F343).toARGB32()
        : const Color(0xFFC51414).toARGB32();
  }
}