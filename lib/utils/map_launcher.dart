import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class MapLauncher {
  // Paleta base claro / oscuro
  static const Color _lightSurface = Colors.white;
  static const Color _darkSurface = Color(0xFF1E1C28);

  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _darkVioletAccent = Color(0xFFB794F4);

  static const Color _lightText = Color(0xFF1F1D2B);
  static const Color _darkText = Color(0xFFF3F1F8);

  static const Color _lightMuted = Color(0xFF6E6B7B);
  static const Color _darkMuted = Color(0xFFA5A0B8);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color _surface(BuildContext context) =>
      _isDark(context) ? _darkSurface : _lightSurface;

  static Color _text(BuildContext context) =>
      _isDark(context) ? _darkText : _lightText;

  static Color _muted(BuildContext context) =>
      _isDark(context) ? _darkMuted : _lightMuted;

  static Color _accent(BuildContext context) =>
      _isDark(context) ? _darkVioletAccent : _primaryViolet;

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
      backgroundColor: _surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final surface = _surface(sheetContext);
        final text = _text(sheetContext);
        final muted = _muted(sheetContext);
        final accent = _accent(sheetContext);
        final dark = _isDark(sheetContext);

        return Container(
          color: surface,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: dark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    '¿Cómo querés llegar?',
                    style: TextStyle(
                      color: text,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                // ─── Opción Mapas (Google Maps, Waze, etc.) ───
                ListTile(
                  leading: const Icon(Icons.map, color: Colors.green),
                  title: Text(
                    'Abrir con la app de Mapas',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Google Maps, Waze, etc.',
                    style: TextStyle(color: muted, fontSize: 12),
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
                        _mostrarError(
                          context,
                          'No hay apps de mapas disponibles',
                        );
                      }
                    } catch (_) {
                      if (!context.mounted) return;
                      _mostrarError(
                        context,
                        'No se pudo abrir la app de mapas',
                      );
                    }
                  },
                ),

                // ─── Opción Uber ───
                if (canLaunchUber)
                  ListTile(
                    leading: Icon(Icons.local_taxi, color: accent),
                    title: Text(
                      'Pedir un Uber',
                      style: TextStyle(
                        color: text,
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
                    title: Text(
                      'Pedir un DiDi',
                      style: TextStyle(
                        color: text,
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