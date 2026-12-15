import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_options.dart';
import 'theme/theme_controller.dart';
import 'theme/app_themes.dart';
import 'login_screen.dart';
import 'menuprincipal.dart';
import 'colectivosyrutas.dart';
import 'eventos.dart';
import 'lugaresconocer.dart';
import 'map_screen.dart';

final ThemeController themeController = ThemeController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await themeController.loadTheme();
  runApp(const QuePaChaJujuyApp());
}

class QuePaChaJujuyApp extends StatelessWidget {
  const QuePaChaJujuyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Qué Pa Cha en Jujuy',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          themeMode: themeController.themeMode,
          initialRoute: '/',
          routes: {
            '/': (context) => const PantallaBienvenida(),
            '/login': (context) => const LoginScreen(),
            '/menu': (context) => const MenuPrincipal(),
            '/colectivos': (context) => const ColectivosY_Rutas(),
            '/eventos': (context) => const EventosScreen(),
            '/lugares': (context) => const LugaresConocerScreen(),
            '/mapa': (context) => const MapScreen(),
          },
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// SPLASH SCREEN CON LÓGICA DE FIREBASE
// ═══════════════════════════════════════════════════════════
class PantallaBienvenida extends StatefulWidget {
  const PantallaBienvenida({super.key});

  @override
  State<PantallaBienvenida> createState() => _PantallaBienvenidaState();
}

class _PantallaBienvenidaState extends State<PantallaBienvenida>
    with TickerProviderStateMixin {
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

  static const Duration _duracionTotal = Duration(seconds: 4);

  late final AnimationController _pulseController;
  late final AnimationController _progressController;
  late final Animation<double> _pulseAnimation;

  String _estadoCarga = 'Salí a descubrir Jujuy...';

  bool _resolverModoOscuro(BuildContext context) {
    if (themeController.isDarkMode) return true;
    if (themeController.themeMode == ThemeMode.dark) return true;
    if (themeController.themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  Color _bg(bool isDark) => isDark ? _darkBg : _lightBg;
  Color _surface(bool isDark) => isDark ? _darkSurface : _lightSurface;
  Color _text(bool isDark) => isDark ? _darkText : _lightText;
  Color _muted(bool isDark) => isDark ? _darkMuted : _lightMuted;
  Color _accent(bool isDark) => isDark ? _darkVioletAccent : _primaryViolet;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: _duracionTotal,
    )..forward();

    _verificarSesion();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _verificarSesion() async {
    await Future.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;
    setState(() => _estadoCarga = 'Preparando tu recorrido...');

    await Future.delayed(const Duration(milliseconds: 2000));
    if (!mounted) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      if (user.email == 'admin@pacha.com') {
        Navigator.pushReplacementNamed(context, '/mapa');
      } else {
        Navigator.pushReplacementNamed(context, '/menu');
      }
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        final isDark = _resolverModoOscuro(context);
        final bg = _bg(isDark);
        final surface = _surface(isDark);
        final text = _text(isDark);
        final muted = _muted(isDark);
        final accent = _accent(isDark);

        return Theme(
          data: isDark ? AppThemes.darkTheme : AppThemes.lightTheme,
          child: Scaffold(
            backgroundColor: bg,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28.0,
                  vertical: 24.0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(height: 12),
                    Column(
                      children: [
                        ScaleTransition(
                          scale: _pulseAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: surface,
                              shape: BoxShape.circle,
                              border: isDark
                                  ? Border.all(
                                      color: accent.withValues(alpha: 0.35),
                                      width: 1.2,
                                    )
                                  : null,
                              boxShadow: [
                                BoxShadow(
                                  color: (isDark ? Colors.black : _primaryViolet)
                                      .withValues(alpha: isDark ? 0.55 : 0.14),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/icono_nuevo_menu.png',
                              height: 190,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) => Icon(
                                Icons.landscape,
                                size: 96,
                                color: accent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Qué Pa Cha',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                            color: text,
                          ),
                        ),
                        Text(
                          'en JUJUY?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'La ciudad, sus encuentros y esos\nlugares que son nuestros.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 30),
                        // Línea de carga con colectivo ilustrado rodando encima
                        AnimatedBuilder(
                          animation: _progressController,
                          builder: (context, child) {
                            const double busWidth = 44;
                            const double busHeight = 28;
                            const double trackHeight = 6;
                            const double wheelRadius = 4.5;

                            return Column(
                              children: [
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final trackWidth = constraints.maxWidth;
                                    final maxTravel = (trackWidth - busWidth)
                                        .clamp(0.0, double.infinity);
                                    final progress = _progressController.value;
                                    final busLeft = progress * maxTravel;

                                    final motorBob =
                                        math.sin(progress * math.pi * 28) * 0.9;
                                    final lineTop = busHeight - wheelRadius + 1;
                                    final busTop =
                                        (lineTop - (busHeight - wheelRadius)) +
                                            motorBob;

                                    return SizedBox(
                                      height: busHeight + 8,
                                      width: trackWidth,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Positioned(
                                            top: lineTop,
                                            left: 0,
                                            right: 0,
                                            child: Container(
                                              height: trackHeight,
                                              decoration: BoxDecoration(
                                                color: accent
                                                    .withValues(alpha: 0.22),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: lineTop,
                                            left: 0,
                                            width: (busLeft + busWidth * 0.5)
                                                .clamp(0.0, trackWidth),
                                            child: Container(
                                              height: trackHeight,
                                              decoration: BoxDecoration(
                                                color: accent,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: busLeft,
                                            top: busTop,
                                            child: SizedBox(
                                              width: busWidth,
                                              height: busHeight,
                                              child: CustomPaint(
                                                painter: _ColectivoPainter(
                                                  primaryColor: accent,
                                                  bodyColor: isDark
                                                      ? const Color(0xFF282538)
                                                      : Colors.white,
                                                  windowColor: isDark
                                                      ? const Color(0xFF423B5E)
                                                      : const Color(0xFFDAD2EC),
                                                  tireColor: isDark
                                                      ? const Color(0xFF0A090E)
                                                      : const Color(0xFF1F1D2B),
                                                  wheelAngle:
                                                      progress * math.pi * 16,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 10),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  child: Text(
                                    _estadoCarga,
                                    key: ValueKey(_estadoCarga),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    Text(
                      'Hecha para quienes viven y visitan Jujuy.',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ColectivoPainter extends CustomPainter {
  final Color primaryColor;
  final Color bodyColor;
  final Color windowColor;
  final Color tireColor;
  final double wheelAngle;

  const _ColectivoPainter({
    required this.primaryColor,
    required this.bodyColor,
    required this.windowColor,
    required this.tireColor,
    required this.wheelAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bodyPaint = Paint()..color = bodyColor;
    final outlinePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    final stripePaint = Paint()..color = primaryColor;
    final windowPaint = Paint()..color = windowColor;
    final tirePaint = Paint()..color = tireColor;
    final hubPaint = Paint()..color = bodyColor;
    final headlightPaint = Paint()..color = const Color(0xFFF5B700);
    final spokePaint = Paint()
      ..color = primaryColor
      ..strokeWidth = 1.1;

    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(3, 3, size.width - 7, size.height - 8),
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(3),
      bottomRight: const Radius.circular(4),
    );

    canvas.drawRRect(bodyRect, bodyPaint);

    canvas.drawRect(
      Rect.fromLTWH(3.5, 11.5, size.width - 8, 3.2),
      stripePaint,
    );

    final win1 = RRect.fromRectAndRadius(
      const Rect.fromLTWH(7, 5.5, 7.5, 4.8),
      const Radius.circular(1.5),
    );
    final win2 = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16.5, 5.5, 7.5, 4.8),
      const Radius.circular(1.5),
    );
    final windshield = RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, 5.5, 9, 7.5),
      const Radius.circular(2),
    );

    canvas.drawRRect(win1, windowPaint);
    canvas.drawRRect(win2, windowPaint);
    canvas.drawRRect(windshield, windowPaint);

    canvas.drawRRect(bodyRect, outlinePaint);

    canvas.drawCircle(Offset(size.width - 5.5, 16.5), 1.6, headlightPaint);

    final wheelY = size.height - 4.5;
    final leftWheelX = 11.5;
    final rightWheelX = size.width - 11.5;

    _dibujarRueda(
      canvas,
      Offset(leftWheelX, wheelY),
      4.5,
      tirePaint,
      hubPaint,
      spokePaint,
    );
    _dibujarRueda(
      canvas,
      Offset(rightWheelX, wheelY),
      4.5,
      tirePaint,
      hubPaint,
      spokePaint,
    );
  }

  void _dibujarRueda(
    Canvas canvas,
    Offset center,
    double radius,
    Paint tirePaint,
    Paint hubPaint,
    Paint spokePaint,
  ) {
    canvas.drawCircle(center, radius, tirePaint);
    canvas.drawCircle(center, radius * 0.48, hubPaint);

    final dx = math.cos(wheelAngle) * (radius * 0.45);
    final dy = math.sin(wheelAngle) * (radius * 0.45);
    canvas.drawLine(
      Offset(center.dx - dx, center.dy - dy),
      Offset(center.dx + dx, center.dy + dy),
      spokePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ColectivoPainter oldDelegate) {
    return oldDelegate.wheelAngle != wheelAngle ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.bodyColor != bodyColor ||
        oldDelegate.windowColor != windowColor ||
        oldDelegate.tireColor != tireColor;
  }
}