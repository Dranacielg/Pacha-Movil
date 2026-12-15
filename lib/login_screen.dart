import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Paleta base claro / oscuro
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

  bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  Color _bg(BuildContext context) => _isDark(context) ? _darkBg : _lightBg;

  Color _surface(BuildContext context) =>
      _isDark(context) ? _darkSurface : _lightSurface;

  Color _text(BuildContext context) =>
      _isDark(context) ? _darkText : _lightText;

  Color _muted(BuildContext context) =>
      _isDark(context) ? _darkMuted : _lightMuted;

  Color _accent(BuildContext context) =>
      _isDark(context) ? _darkVioletAccent : _primaryViolet;

  Color _border(BuildContext context) =>
      _isDark(context) ? Colors.white12 : Colors.black12;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _iniciarSesion() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _mostrarSnack('Completá todos los campos');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      if (email == 'admin@pacha.com') {
        Navigator.pushReplacementNamed(context, '/mapa');
      } else {
        Navigator.pushReplacementNamed(context, '/menu');
      }
    } on FirebaseAuthException catch (e) {
      String mensaje = 'Correo o contraseña incorrectos';
      if (e.code == 'invalid-email') {
        mensaje = 'El email no es válido';
      } else if (e.code == 'too-many-requests') {
        mensaje = 'Demasiados intentos. Esperá unos minutos.';
      } else if (e.code == 'network-request-failed') {
        mensaje = 'Sin conexión. Revisá tu internet.';
      }
      if (!mounted) return;
      _mostrarSnack(mensaje, color: Colors.redAccent);
    } catch (_) {
      if (!mounted) return;
      _mostrarSnack('Ocurrió un error inesperado. Intentá de nuevo.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _recuperarPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      _mostrarSnack(
        'Primero escribí tu email arriba. Después tocá de nuevo.',
        duration: const Duration(seconds: 3),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      _mostrarSnack(
        '📧 Si el email está registrado, te enviamos instrucciones. '
        'Revisá tu bandeja (y el spam).',
        duration: const Duration(seconds: 5),
      );
    } on FirebaseAuthException catch (e) {
      String mensaje = 'No pudimos enviar el correo';
      if (e.code == 'invalid-email') {
        mensaje = 'El email no es válido';
      } else if (e.code == 'network-request-failed') {
        mensaje = 'Sin conexión. Revisá tu internet.';
      }
      if (!mounted) return;
      _mostrarSnack(mensaje);
    } catch (_) {
      if (!mounted) return;
      _mostrarSnack('Ocurrió un error inesperado. Intentá de nuevo.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _mostrarSnack(
    String mensaje, {
    Color? color,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            mensaje,
            style: color != null ? TextStyle(color: color) : null,
          ),
          duration: duration,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final bg = _bg(context);
    final text = _text(context);
    final muted = _muted(context);
    final accent = _accent(context);

    return Scaffold(
      backgroundColor: bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBanner(context),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Volvé a encontrarte.',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ingresá y descubrí la ciudad, sus encuentros y esos lugares que son nuestros.',
                      style: TextStyle(
                        fontSize: 13,
                        color: muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Campo Email
                    _FieldLabel('Email', color: text),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _emailController,
                      style: TextStyle(color: text),
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        context,
                        hint: 'Tu email',
                        icon: Icons.mail_outline,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Campo Contraseña
                    _FieldLabel('Contraseña', color: text),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(color: text),
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _isLoading ? null : _iniciarSesion(),
                      decoration: _inputDecoration(
                        context,
                        hint: 'Tu contraseña',
                        icon: Icons.lock_outline,
                        suffix: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: muted,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // ¿Olvidaste tu contraseña?
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isLoading ? null : _recuperarPassword,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          '¿Olvidaste tu contraseña?',
                          style: TextStyle(
                            color: muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Botón Iniciar sesión
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _iniciarSesion,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryViolet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.4,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Iniciar sesión',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward, size: 18),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Pie de página
                    Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '¿Todavía no tenés cuenta? ',
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            ),
                            child: Text(
                              'Registrate',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context) {
    final bg = _bg(context);
    final text = _text(context);

    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/banner_login.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              color: _primaryViolet,
              child: const Center(
                child: Icon(Icons.image, color: Colors.white38, size: 50),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.25),
                  bg.withValues(alpha: 0.25),
                  bg,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: text,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'PURMAMARCA - JUJUY, ARGENTINA',
                      style: TextStyle(
                        color: text,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    final surface = _surface(context);
    final accent = _accent(context);
    final border = _border(context);
    final dark = _isDark(context);

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: dark ? Colors.white38 : Colors.black38,
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: accent),
      suffixIcon: suffix,
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final Color color;
  const _FieldLabel(this.text, {required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}