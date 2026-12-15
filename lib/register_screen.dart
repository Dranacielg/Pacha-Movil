import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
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

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Un solo booleano para ambos campos: al mostrar/ocultar uno, se sincroniza el otro
  bool _obscurePassword = true;
  bool _termsAccepted = false;
  bool _cargando = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _registrarse() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _mostrarSnack('Completá todos los campos');
      return;
    }

    if (password != confirmPassword) {
      _mostrarSnack('Las contraseñas no coinciden');
      return;
    }

    if (password.length < 6) {
      _mostrarSnack('La contraseña debe tener al menos 6 caracteres');
      return;
    }

    if (!_termsAccepted) {
      _mostrarSnack('Debes aceptar los términos y condiciones');
      return;
    }

    setState(() => _cargando = true);

    try {
      final userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user;
      if (user != null) {
        await user.updateDisplayName(name);
        await user.reload();
      }

      if (!mounted) return;
      _mostrarSnack('¡Cuenta creada con éxito! Ya podés iniciar sesión.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      String mensaje = 'Error al registrar';
      if (e.code == 'weak-password') mensaje = 'La contraseña es muy débil';
      if (e.code == 'email-already-in-use') {
        mensaje = 'Ese correo ya está registrado';
      }
      if (e.code == 'invalid-email') {
        mensaje = 'El formato del correo no es válido';
      }
      if (!mounted) return;
      _mostrarSnack(mensaje);
    } catch (_) {
      if (!mounted) return;
      _mostrarSnack('Ocurrió un error inesperado. Intentá de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _mostrarSnack(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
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
        title: const Text(
          'Registro',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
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
                      'Jujuy se vive mejor\njuntos.',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Creá tu cuenta, guardá tus lugares favoritos y no te pierdas ningún encuentro.',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 24),

                    // Nombre
                    _FieldLabel('Nombre y apellido', color: text),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameController,
                      style: TextStyle(color: text),
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        context,
                        hint: '¿Cómo te llamás?',
                        icon: Icons.person_outline,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Email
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
                    const SizedBox(height: 16),

                    // Contraseña
                    _FieldLabel('Contraseña', color: text),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(color: text),
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        context,
                        hint: 'Creá una contraseña',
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
                    const SizedBox(height: 4),
                    Text(
                      'Usá al menos 6 caracteres.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                    const SizedBox(height: 16),

                    // Confirmar contraseña
                    _FieldLabel('Confirmar contraseña', color: text),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _confirmPasswordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(color: text),
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      decoration: _inputDecoration(
                        context,
                        hint: 'Repetí tu contraseña',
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
                    const SizedBox(height: 16),

                    // Términos
                    Row(
                      children: [
                        Checkbox(
                          value: _termsAccepted,
                          activeColor: _primaryViolet,
                          checkColor: Colors.white,
                          side: BorderSide(color: muted),
                          onChanged: (val) =>
                              setState(() => _termsAccepted = val ?? false),
                        ),
                        Expanded(
                          child: Text(
                            'Acepto los Términos y condiciones y la Política de privacidad.',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Botón Crear cuenta
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _cargando ? null : _registrarse,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryViolet,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _cargando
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
                                    'Crear mi cuenta',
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
                    const SizedBox(height: 20),

                    // Pie
                    Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '¿Ya tenés cuenta? ',
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Text(
                              'Iniciá sesión',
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
      height: 200,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/bannercerros.png',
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
                  Colors.black.withValues(alpha: 0.35),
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
                      'CERROS 7 COLORES - JUJUY, ARGENTINA',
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