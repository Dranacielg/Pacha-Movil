import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MenuPrincipal extends StatefulWidget {
  const MenuPrincipal({super.key});

  @override
  State<MenuPrincipal> createState() => _MenuPrincipalState();
}

class _MenuPrincipalState extends State<MenuPrincipal> {
  // Colores de referencia
  static const Color _bgColor = Color(0xFFF6F5FA);
  static const Color _surfaceColor = Colors.white;
  static const Color _primaryViolet = Color(0xFF6B3FA0);
  static const Color _textDark = Color(0xFF1F1D2B);
  static const Color _textMuted = Color(0xFF6E6B7B);

  String get _nombreUsuario {
    final user = FirebaseAuth.instance.currentUser;

    if (user?.email == 'admin@pacha.com') return 'Admin';

    final nombre = user?.displayName?.trim();
    if (nombre != null && nombre.isNotEmpty) {
      return nombre.split(' ').first;
    }

    final email = user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }

    return 'vecino';
  }

  // ⬇️ NUEVO: saludo dinámico según la hora
  String get _saludo {
    final h = DateTime.now().hour;
    if (h >= 6 && h < 12) return 'Buen día';
    if (h >= 12 && h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  bool get _esAdmin =>
      FirebaseAuth.instance.currentUser?.email == 'admin@pacha.com';

  // ⬇️ NUEVO: manejar selección del menú de 3 líneas
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'perfil':
        await _mostrarEditarPerfil();
        break;
      case 'admin':
        Navigator.pushReplacementNamed(context, '/mapa');
        break;
      case 'salir':
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/login');
        break;
    }
  }

  void _onItemTapped(int index) {
    switch (index) {
      case 1:
        Navigator.pushReplacementNamed(context, '/colectivos');
        break;
      case 2:
        Navigator.pushReplacementNamed(context, '/eventos');
        break;
      case 3:
        Navigator.pushReplacementNamed(context, '/lugares');
        break;
    }
  }

  // ══════════════════════════════════════════
  // EDITAR PERFIL
  // ══════════════════════════════════════════
  Future<void> _mostrarEditarPerfil() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final nombreCtrl = TextEditingController(text: user.displayName ?? '');

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surfaceColor,
          title: const Text(
            'Editar perfil',
            style: TextStyle(color: _textDark),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Cuenta: ${user.email ?? ""}',
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Nombre',
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nombreCtrl,
                  style: const TextStyle(color: _textDark),
                  decoration: const InputDecoration(
                    hintText: 'Tu nombre',
                    hintStyle: TextStyle(color: Colors.black38),
                    filled: true,
                    fillColor: _bgColor,
                    border: OutlineInputBorder(borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(color: Colors.black12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.lock_reset,
                    color: _primaryViolet,
                  ),
                  title: const Text(
                    'Cambiar contraseña',
                    style: TextStyle(color: _textDark, fontSize: 13),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.black38,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _cambiarPassword();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.email,
                    color: _primaryViolet,
                  ),
                  title: const Text(
                    'Cambiar email',
                    style: TextStyle(color: _textDark, fontSize: 13),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.black38,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _cambiarEmail();
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryViolet,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final nuevoNombre = nombreCtrl.text.trim();
                try {
                  await user.updateDisplayName(
                    nuevoNombre.isEmpty ? null : nuevoNombre,
                  );
                  await user.reload();
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (!mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ Nombre actualizado')),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      );
    } finally {
      nombreCtrl.dispose();
    }
  }

  Future<void> _cambiarPassword() async {
    final actualCtrl = TextEditingController();
    final nuevaCtrl = TextEditingController();

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surfaceColor,
          title: const Text(
            'Cambiar contraseña',
            style: TextStyle(color: _textDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: actualCtrl,
                obscureText: true,
                style: const TextStyle(color: _textDark),
                decoration: const InputDecoration(
                  labelText: 'Contraseña actual',
                  labelStyle: TextStyle(color: _textMuted),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nuevaCtrl,
                obscureText: true,
                style: const TextStyle(color: _textDark),
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña',
                  labelStyle: TextStyle(color: _textMuted),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryViolet,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cambiar'),
            ),
          ],
        ),
      );

      if (ok != true) return;
      if (nuevaCtrl.text.length < 6) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'La nueva contraseña debe tener al menos 6 caracteres',
            ),
          ),
        );
        return;
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) return;

      try {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: actualCtrl.text,
        );
        await user.reauthenticateWithCredential(cred);
        await user.updatePassword(nuevaCtrl.text);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Contraseña actualizada')),
        );
      } on FirebaseAuthException catch (e) {
        var msg = 'Error al cambiar contraseña';
        if (e.code == 'wrong-password') {
          msg = 'La contraseña actual es incorrecta';
        } else if (e.code == 'weak-password') {
          msg = 'La nueva contraseña es muy débil';
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } finally {
      actualCtrl.dispose();
      nuevaCtrl.dispose();
    }
  }

  Future<void> _cambiarEmail() async {
    final passCtrl = TextEditingController();
    final emailCtrl = TextEditingController(
      text: FirebaseAuth.instance.currentUser?.email ?? '',
    );

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surfaceColor,
          title: const Text(
            'Cambiar email',
            style: TextStyle(color: _textDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: _textDark),
                decoration: const InputDecoration(
                  labelText: 'Nuevo email',
                  labelStyle: TextStyle(color: _textMuted),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                style: const TextStyle(color: _textDark),
                decoration: const InputDecoration(
                  labelText: 'Tu contraseña actual (para confirmar)',
                  labelStyle: TextStyle(color: _textMuted),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryViolet,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cambiar'),
            ),
          ],
        ),
      );

      if (ok != true) return;
      final nuevoEmail = emailCtrl.text.trim();
      if (nuevoEmail.isEmpty || !nuevoEmail.contains('@')) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email inválido')),
        );
        return;
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) return;

      try {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: passCtrl.text,
        );
        await user.reauthenticateWithCredential(cred);
        await user.verifyBeforeUpdateEmail(nuevoEmail);
        await user.reload();

        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '📧 Te enviamos un correo a la nueva dirección. '
              'Hacé clic en el enlace para confirmar el cambio.',
            ),
            duration: Duration(seconds: 6),
          ),
        );
      } on FirebaseAuthException catch (e) {
        var msg = 'Error al cambiar email';
        if (e.code == 'wrong-password') {
          msg = 'La contraseña actual es incorrecta';
        } else if (e.code == 'invalid-email') {
          msg = 'El email no es válido';
        } else if (e.code == 'email-already-in-use') {
          msg = 'Ese email ya está registrado';
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } finally {
      passCtrl.dispose();
      emailCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ═══ BANNER SUPERIOR CON CORTE EN OLA ═══
            _buildTopBanner(context),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 12.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'QUE PA CHA EN JUJUY?',
                    style: TextStyle(
                      fontSize: 11,
                      color: _textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '¿Qué pinta hacer hoy?',
                    style: TextStyle(fontSize: 14, color: _textMuted),
                  ),
                  const SizedBox(height: 16),

                  _buildCategoryCard(
                    title: 'Colectivos y rutas',
                    subtitle: 'Líneas, recorridos y cómo llegar a un destino.',
                    imagePath: 'assets/colesyrutas.jpeg',
                    route: '/colectivos',
                  ),
                  const SizedBox(height: 16),

                  _buildCategoryCard(
                    title: 'Eventos en la Ciudad',
                    subtitle: 'Fiestas, ferias y recitales.',
                    imagePath: 'assets/eventos.jpeg',
                    route: '/eventos',
                  ),
                  const SizedBox(height: 16),

                  _buildCategoryCard(
                    title: 'Lugares Para Conocer',
                    subtitle: 'Cine, plazas, compras, restaurantes, y más.',
                    imagePath: 'assets/lugaresconocer.jpeg',
                    route: '/lugares',
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildTopBanner(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return ClipPath(
      clipper: _BannerWaveClipper(),
      child: Container(
        width: double.infinity,
        height: 250 + topPadding,
        color: _primaryViolet,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/banne_heroes.jpg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: _primaryViolet,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.landscape,
                  color: Colors.white38,
                  size: 48,
                ),
              ),
            ),
            // Degradado oscuro para legibilidad del texto y botones
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.black.withValues(alpha: 0.20),
                    Colors.black.withValues(alpha: 0.65),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPadding + 12, 12, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Qué pasa en Jujuy?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.menu,
                          color: Colors.white,
                          size: 26,
                        ),
                        tooltip: 'Opciones',
                        color: _surfaceColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: _onMenuSelected,
                        itemBuilder: (context) => [
                          const PopupMenuItem<String>(
                            value: 'perfil',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.edit,
                                  size: 16,
                                  color: _textMuted,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Editar perfil',
                                  style: TextStyle(
                                    color: _textDark,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_esAdmin)
                            const PopupMenuItem<String>(
                              value: 'admin',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.admin_panel_settings,
                                    size: 16,
                                    color: _primaryViolet,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Panel Admin',
                                    style: TextStyle(
                                      color: _primaryViolet,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const PopupMenuItem<String>(
                            value: 'salir',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.logout,
                                  size: 16,
                                  color: _primaryViolet,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Cerrar sesión',
                                  style: TextStyle(
                                    color: _primaryViolet,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_saludo,',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$_nombreUsuario · ¿Qué podemos hacer hoy?',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required String imagePath,
    required String route,
  }) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, route),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  color: Color(0xFFEAE7F2),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  child: Image.asset(
                    imagePath,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Center(
                      child: Icon(
                        Icons.image,
                        color: Colors.black26,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: _textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _bgColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.arrow_outward,
                      size: 16,
                      color: _primaryViolet,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: _surfaceColor,
        border: Border(
          top: BorderSide(color: Colors.black12, width: 0.5),
        ),
      ),
      child: BottomNavigationBar(
        backgroundColor: Colors.transparent,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: _primaryViolet,
        unselectedItemColor: _textMuted,
        currentIndex: 0,
        onTap: _onItemTapped,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        elevation: 0,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Inicio',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.directions_bus_outlined),
            label: 'Colectivos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_outlined),
            label: 'Eventos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.place_outlined),
            label: 'Lugares',
          ),
        ],
      ),
    );
  }
}

class _BannerWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 24);

    path.cubicTo(
      size.width * 0.25,
      size.height + 6,
      size.width * 0.45,
      size.height - 34,
      size.width * 0.70,
      size.height - 14,
    );

    path.cubicTo(
      size.width * 0.85,
      size.height - 2,
      size.width * 0.94,
      size.height - 18,
      size.width,
      size.height - 10,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}