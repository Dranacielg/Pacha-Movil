import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_options.dart';
import 'login_screen.dart';
import 'menuprincipal.dart';
import 'colectivosyrutas.dart';
import 'eventos.dart';
import 'lugaresconocer.dart';
import 'map_screen.dart';
import'dart:math' as math;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const QuePaChaJujuyApp());
}

class QuePaChaJujuyApp extends StatelessWidget {
  const QuePaChaJujuyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Qué Pa Cha en Jujuy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF131622),
        primaryColor: const Color(0xFFFF7F6C),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Colors.white24),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFFF7F6C)),
          ),
        ),
      ),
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
  // Paleta de referencia
  static const Color _bgColor = Color(0xFFF6F5FA);
  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _textDark = Color(0xFF1F1D2B);
  static const Color _textMuted = Color(0xFF6E6B7B);

  static const Duration _duracionTotal = Duration(seconds: 4);

  late final AnimationController _pulseController;
  late final AnimationController _progressController;
  late final Animation<double> _pulseAnimation;

  String _estadoCarga = 'Salí a descubrir Jujuy...';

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
    return Scaffold(
      backgroundColor: _bgColor,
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
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: _primaryViolet.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/icono_nuevo_menu.png',
                        height: 190,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.landscape,
                          size: 96,
                          color: _primaryViolet,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Qué Pa Cha',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                      color: _textDark,
                    ),
                  ),
                  const Text(
                    'en JUJUY?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                      color: _primaryViolet,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'La ciudad, sus encuentros y esos\nlugares que son nuestros.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: _textMuted,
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

                              // Leve vibración del motor al avanzar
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
                                    // Línea base
                                    Positioned(
                                      top: lineTop,
                                      left: 0,
                                      right: 0,
                                      child: Container(
                                        height: trackHeight,
                                        decoration: BoxDecoration(
                                          color: _primaryViolet
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                    ),
                                    // Tramo completado hasta el centro del cole
                                    Positioned(
                                      top: lineTop,
                                      left: 0,
                                      width: (busLeft + busWidth * 0.5)
                                          .clamp(0.0, trackWidth),
                                      child: Container(
                                        height: trackHeight,
                                        decoration: BoxDecoration(
                                          color: _primaryViolet,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                    ),
                                    // Colectivo ilustrado
                                    Positioned(
                                      left: busLeft,
                                      top: busTop,
                                      child: SizedBox(
                                        width: busWidth,
                                        height: busHeight,
                                        child: CustomPaint(
                                          painter: _ColectivoPainter(
                                            primaryColor: _primaryViolet,
                                            wheelAngle: progress * math.pi * 16,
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
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _primaryViolet,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
              const Text(
                'Hecha para quienes viven y visitan Jujuy.',
                style: TextStyle(fontSize: 11, color: _textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColectivoPainter extends CustomPainter {
  final Color primaryColor;
  final double wheelAngle;

  const _ColectivoPainter({
    required this.primaryColor,
    required this.wheelAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bodyPaint = Paint()..color = Colors.white;
    final outlinePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    final stripePaint = Paint()..color = primaryColor;
    final windowPaint = Paint()..color = const Color(0xFFDAD2EC);
    final tirePaint = Paint()..color = const Color(0xFF1F1D2B);
    final hubPaint = Paint()..color = Colors.white;
    final headlightPaint = Paint()..color = const Color(0xFFF5B700);

    // Carrocería principal
    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(3, 3, size.width - 7, size.height - 8),
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(8),
      bottomLeft: const Radius.circular(3),
      bottomRight: const Radius.circular(4),
    );

    canvas.drawRRect(bodyRect, bodyPaint);

    // Franja violeta central
    canvas.drawRect(
      Rect.fromLTWH(3.5, 11.5, size.width - 8, 3.2),
      stripePaint,
    );

    // Ventanillas y parabrisas delantero (derecha)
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

    // Contorno del cole
    canvas.drawRRect(bodyRect, outlinePaint);

    // Farol delantero
    canvas.drawCircle(Offset(size.width - 5.5, 16.5), 1.6, headlightPaint);

    // Ruedas sobre la línea
    final wheelY = size.height - 4.5;
    final leftWheelX = 11.5;
    final rightWheelX = size.width - 11.5;

    _dibujarRueda(canvas, Offset(leftWheelX, wheelY), 4.5, tirePaint, hubPaint, stripePaint);
    _dibujarRueda(canvas, Offset(rightWheelX, wheelY), 4.5, tirePaint, hubPaint, stripePaint);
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

    // Rayo giratorio para notar el movimiento de la rueda
    final dx = math.cos(wheelAngle) * (radius * 0.45);
    final dy = math.sin(wheelAngle) * (radius * 0.45);
    canvas.drawLine(
      Offset(center.dx - dx, center.dy - dy),
      Offset(center.dx + dx, center.dy + dy),
      spokePaint..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _ColectivoPainter oldDelegate) {
    return oldDelegate.wheelAngle != wheelAngle ||
        oldDelegate.primaryColor != primaryColor;
  }
}