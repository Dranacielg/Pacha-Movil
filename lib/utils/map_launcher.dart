import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class MapLauncher {
  static Future<void> showAppChooser({
    required BuildContext context,
    required double lat,
    required double lng,
    required String nombreLugar,
  }) async {
    // 1. Uber: formato actualizado (2026).
    // Uber dejó de reconocer el formato `dropoff[latitude]` y ahora espera
    // `dropoff_latitude`, `dropoff_longitude`, etc.
    final uberUri = Uri(
      scheme: 'uber',
      host: '',
      queryParameters: {
        'action': 'setPickup',
        'pickup': 'my_location',
        'dropoff_latitude': lat.toString(),
        'dropoff_longitude': lng.toString(),
        'dropoff_nickname': nombreLugar,
      },
    );
    final canLaunchUber = await canLaunchUrl(uberUri);

    // 2. DiDi: se mantiene el esquema directo. Si en el futuro DiDi lo
    // cambia, el try-catch evitará un crash y mostraremos un aviso.
    final didiUri = Uri.parse(
      'didiglobal://?lat=$lat&lng=$lng&name=${Uri.encodeComponent(nombreLugar)}',
    );
    final canLaunchDidi = await canLaunchUrl(didiUri);

    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E2235),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  '¿Cómo querés llegar?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              // ─── Opción Mapas (Google Maps, Waze, etc.) ───
              ListTile(
                leading: const Icon(Icons.map, color: Colors.green),
                title: const Text(
                  'Abrir con la app de Mapas',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Google Maps, Waze, etc.',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);

                  final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng');
                  final fallbackUri = Uri.parse(
                    'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
                  );

                  try {
                    // platformDefault: en Android muestra el selector de
                    // aplicaciones si hay más de una que maneje `geo:`.
                    if (await canLaunchUrl(geoUri)) {
                      await launchUrl(
                        geoUri,
                        mode: LaunchMode.platformDefault,
                      );
                    } else if (await canLaunchUrl(fallbackUri)) {
                      await launchUrl(
                        fallbackUri,
                        mode: LaunchMode.externalApplication,
                      );
                    } else {
                      _mostrarError(context, 'No hay apps de mapas disponibles');
                    }
                  } catch (_) {
                    if (!context.mounted) return;
                    _mostrarError(context, 'No se pudo abrir la app de mapas');
                  }
                },
              ),

              // ─── Opción Uber ───
              if (canLaunchUber)
                ListTile(
                  leading: const Icon(Icons.local_taxi, color: Colors.white),
                  title: const Text(
                    'Pedir un Uber',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    try {
                      await launchUrl(
                        uberUri,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      _mostrarError(
                        context,
                        'No se pudo abrir Uber. Verificá que esté instalado.',
                      );
                    }
                  },
                ),

              // ─── Opción DiDi ───
              if (canLaunchDidi)
                ListTile(
                  leading: const Icon(
                    Icons.local_taxi,
                    color: Colors.orangeAccent,
                  ),
                  title: const Text(
                    'Pedir un DiDi',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    try {
                      await launchUrl(
                        didiUri,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      _mostrarError(
                        context,
                        'No se pudo abrir DiDi. Verificá que esté instalado.',
                      );
                    }
                  },
                ),

              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  static void _mostrarError(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}