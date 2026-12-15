import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class MapLauncher {
  static const Color _surfaceColor = Colors.white;
  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _textDark = Color(0xFF1F1D2B);
  static const Color _textMuted = Color(0xFF6E6B7B);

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
      backgroundColor: _surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 10),
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  '¿Cómo querés llegar?',
                  style: TextStyle(
                    color: _textDark,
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
                  style: TextStyle(
                    color: _textDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Google Maps, Waze, etc.',
                  style: TextStyle(color: _textMuted, fontSize: 12),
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
                      if (!context.mounted) return;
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
                  leading: const Icon(Icons.local_taxi, color: _primaryViolet),
                  title: const Text(
                    'Pedir un Uber',
                    style: TextStyle(
                      color: _textDark,
                      fontWeight: FontWeight.w600,
                    ),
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
                  leading: Icon(
                    Icons.local_taxi,
                    color: Colors.orange.shade700,
                  ),
                  title: const Text(
                    'Pedir un DiDi',
                    style: TextStyle(
                      color: _textDark,
                      fontWeight: FontWeight.w600,
                    ),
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
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(mensaje),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}