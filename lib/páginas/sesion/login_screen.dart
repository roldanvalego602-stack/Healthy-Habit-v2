import 'package:flutter/material.dart';
import '../../tema/healthy_theme.dart';
import '../../tema/healthy_visual_mode.dart';
import '../../servicios/healthy_voice_guide.dart';
import 'package:flutter/gestures.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:healthy_habit/p%C3%A1ginas/inicio.dart';
import 'package:healthy_habit/p%C3%A1ginas/sesion/olvidar_contrasena.dart';
import 'package:healthy_habit/servicios/autenticacion_servicio.dart';

import 'signup_screen.dart';
import '../../servicios/shop_demo_bootstrap.dart';
import 'terminos_condiciones_screen.dart';
import 'sobre_nosotros_screen.dart';

// ---------- Palette (shared across both auth screens) ----------
class AppColors {
  static Color get navy => HealthyAdaptive.text;
  static const green = Color(0xFF34C77B);
  static const greenDark = Color(0xFF1FA866);
  static const yellowBg = Color(0xFFFCEEB5);
  static const purpleBg = Color(0xFFE6DDF7);
  static const purpleText = Color(0xFF8B5CF6);
  static const mintBg = Color(0xFFCFF3DD);
  static const blue = Color(0xFF3B82F6);
  static Color get textDark => HealthyAdaptive.text;
  static Color get textGrey => HealthyAdaptive.muted;
  static Color get fieldBorder => HealthyAdaptive.border;
}

// =====================================================================
// LOGIN SCREEN
// =====================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _accessibilityOpen = false;

  // Controladores y servicio de autenticación
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showRecoveryMessage() async {
    final continuar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: HealthyAdaptive.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Row(
          children: [
            const Icon(Icons.favorite_rounded, color: AppColors.greenDark),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Mr. Healthy te acompaña',
                  style: TextStyle(color: AppColors.textDark, fontSize: 19)),
            ),
          ],
        ),
        content: Text(
          '¿Olvidaste tu contraseña? No te preocupes: tus hábitos y tu progreso '
          'siguen asociados a tu cuenta. Te ayudaremos a recuperar el acceso '
          'mediante un enlace seguro enviado a tu correo electrónico.',
          style: TextStyle(color: AppColors.textGrey, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.greenDark),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Recuperar mi cuenta'),
          ),
        ],
      ),
    );
    if (!mounted || continuar != true) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );
  }

  // Método para iniciar sesión con correo y contraseña

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa tu correo y contraseña.')),
      );
      return;
    }

    try {
      final user = await _authService.signIn(email: email, password: password);

      if (!mounted || user == null) return;

      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen2()));
    } on EmailNotVerifiedException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          duration: const Duration(seconds: 7),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String mensaje;
      switch (e.code) {
        case 'invalid-email':
          mensaje = 'El correo electrónico no es válido.';
          break;
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          mensaje = 'Correo o contraseña incorrectos.';
          break;
        case 'too-many-requests':
          mensaje = 'Demasiados intentos. Espera un momento.';
          break;
        case 'network-request-failed':
          mensaje = 'Error de conexión. Comprueba tu internet.';
          break;
        default:
          mensaje = 'No se pudo iniciar sesión. Inténtalo de nuevo.';
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ocurrió un error al iniciar sesión.')),
      );
    }
  }

  Future<void> _handleDemoLogin() async {
    if (_isLoading || !ShopDemoBootstrap.officialHabitsEnabled) return;
    setState(() => _isLoading = true);
    try {
      final user = await _authService.signInToIsolatedDemo();
      if (!mounted || user == null) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen2()),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo iniciar sesión de prueba: $error'),
      ));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Método para iniciar sesión con Google
  Future<void> _handleGoogleLogin() async {
    setState(() => _isLoading = true);

    try {
      User? user = await _authService.signInWithGoogle();

      if (user != null) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const HomeScreen2()),
          );
        }
      } else {
        // El usuario canceló el flujo de selección de Google
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Se canceló el inicio de sesión con Google.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('ERROR DETALLADO DE GOOGLE: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error con Google: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HealthyAdaptive.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),

              Semantics(
                button: true,
                expanded: _accessibilityOpen,
                child: Material(
                  color: HealthyAdaptive.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    key: const ValueKey('login-accesibilidad-menu'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(
                      () => _accessibilityOpen = !_accessibilityOpen),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 12),
                      child: Row(children: [
                        Icon(Icons.accessibility_new_rounded,
                          color: AppColors.greenDark),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text('Opciones de accesibilidad',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        Icon(_accessibilityOpen
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded),
                      ]),
                    ),
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                curve: Curves.easeInOutCubic,
                child: _accessibilityOpen
                    ? Column(children: [
              AnimatedBuilder(
                animation: HealthyVisualController.instance,
                builder: (context, _) => Semantics(
                  label: 'Preferencia de accesibilidad: alto contraste',
                  toggled: HealthyVisualController.instance.highContrast,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: const ValueKey('login-alto-contraste'),
                      icon: const Icon(Icons.contrast_rounded),
                      label: Text(HealthyVisualController.instance.highContrast
                          ? 'Contraste normal'
                          : 'Alto contraste'),
                      onPressed: () async {
                        try {
                          await HealthyVisualController.instance.setHighContrast(
                            !HealthyVisualController.instance.highContrast);
                        } catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text(
                              'No se pudo guardar el contraste.')));
                        }
                      },
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: HealthyVoiceGuide.instance.enabled,
                builder: (context, active, _) => Semantics(
                  toggled: active,
                  label: 'Lector de voz propio de Healthy Habit',
                  child: SwitchListTile.adaptive(
                    key: const ValueKey('login-lector-healthy-habit'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.record_voice_over_rounded),
                    title: const Text('Lectura por voz'),
                    subtitle: const Text(
                      'Actívala antes de iniciar sesión. '
                      'La voz puede leer instrucciones de Healthy Habit.'),
                    value: active,
                    onChanged: (value) async {
                      try {
                        await HealthyVoiceGuide.instance.setEnabled(value);
                        if (value) {
                          await HealthyVoiceGuide.instance.speak(
                            'Lectura por voz activada. '
                            'Introduce tu correo y contraseña para iniciar sesión.');
                        }
                      } catch (_) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text(
                            'No se pudo guardar la lectura por voz.')),
                        );
                      }
                    },
                  ),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: HealthyVoiceGuide.instance.easyNavigation,
                builder: (context, active, _) => SwitchListTile.adaptive(
                  key: const ValueKey('login-navegacion-asistida'),
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.accessibility_new_rounded),
                  title: const Text('Navegación asistida'),
                  subtitle: const Text(
                    'Al entrar, muestra un menú con botones grandes '
                    'para las principales funciones.'),
                  value: active,
                  onChanged: (value) async {
                    try {
                      await HealthyVoiceGuide.instance.setEasyNavigation(value);
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text(
                          'No se pudo guardar la navegación asistida.')));
                    }
                  },
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('login-escuchar-ayuda'),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Escuchar instrucciones'),
                  onPressed: () => HealthyVoiceGuide.instance.speak(
                    'Bienvenido a Healthy Habit. '
                    'Ingresa tu correo electrónico y tu contraseña. '
                    'También puedes recuperar tu contraseña o crear una cuenta. '
                    'La lectura por voz se puede activar o desactivar aquí '
                    'y se conserva para futuras sesiones.',
                    preview: true,
                  ),
                ),
              ),
              const SizedBox(height: 8),

                      ])
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 14),

              // Logo real de Healthy Habit
              Center(
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: Image.asset(
                    'assets/logo/MrHealty.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      debugPrint('Error al cargar el logo: $error');

                      return Icon(
                        Icons.image_not_supported_outlined,
                        size: 40,
                        color: AppColors.textGrey,
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Text(
                'Healthy Habit',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Qué bueno verte de nuevo',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: AppColors.textGrey),
              ),

              const SizedBox(height: 32),

              const FieldLabel('Correo electrónico'),
              const SizedBox(height: 8),

              AuthTextField(
                label: 'Correo electrónico',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                hint: 'ejemplo@correo.com',
                icon: Icons.mail_outline_rounded,
                controller: _emailController,
              ),

              const SizedBox(height: 20),

              const FieldLabel('Contraseña'),
              const SizedBox(height: 8),

              AuthTextField(
                label: 'Contraseña',
                textInputAction: TextInputAction.done,
                hint: 'Ingresa tu contraseña',
                icon: Icons.lock_outline_rounded,
                obscureText: _obscurePassword,
                controller: _passwordController,
                suffix: IconButton(
                  tooltip: _obscurePassword
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.textGrey,
                    size: 20,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),

              const SizedBox(height: 10),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _showRecoveryMessage,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '¿Olvidaste tu contraseña?',
                    style: TextStyle(
                      color: AppColors.greenDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child:
                      _isLoading
                          ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: HealthyAdaptive.surface,
                              strokeWidth: 2.5,
                            ),
                          )
                          : const Text(
                            'Iniciar sesión',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                ),
              ),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: Divider(color: AppColors.fieldBorder, height: 1),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'o',
                      style: TextStyle(color: AppColors.textGrey),
                    ),
                  ),
                  Expanded(
                    child: Divider(color: AppColors.fieldBorder, height: 1),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              if (ShopDemoBootstrap.officialHabitsEnabled)
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: _isLoading ? null : _handleDemoLogin,
                    icon: const Icon(Icons.science_outlined),
                    label: const Text('Entrar al entorno de pruebas'),
                  ),
                )
              else
                SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _handleGoogleLogin,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: HealthyAdaptive.surface,
                    side: BorderSide(color: AppColors.fieldBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GoogleG(),
                      SizedBox(width: 10),
                      Text(
                        'Continuar con Google',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Center(
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textGrey,
                    ),
                    children: [
                      const TextSpan(text: '¿Aún no tienes cuenta? '),
                      TextSpan(
                        text: 'Crear cuenta',
                        style: const TextStyle(
                          color: AppColors.greenDark,
                          fontWeight: FontWeight.w800,
                        ),
                        recognizer:
                            TapGestureRecognizer()
                              ..onTap = () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const SignUpScreen(),
                                  ),
                                );
                              },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Enlaces legales / informativos
              const _LegalLinks(),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Enlaces: Términos y condiciones · Sobre nosotros
// =====================================================================
class _LegalLinks extends StatelessWidget {
  const _LegalLinks();

  Widget _link(BuildContext context, String label, Widget page) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.greenDark,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.greenDark,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Al continuar aceptas nuestros',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        const SizedBox(height: 2),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _link(
              context,
              'Términos y condiciones',
              const TerminosCondicionesScreen(),
            ),
            Text(
              '·',
              style: TextStyle(fontSize: 14, color: AppColors.textGrey),
            ),
            _link(context, 'Sobre nosotros', const SobreNosotrosScreen()),
          ],
        ),
      ],
    );
  }
}

// =====================================================================
// Shared widgets (used by both login_screen.dart and signup_screen.dart)
// =====================================================================

class FieldLabel extends StatelessWidget {
  final String text;

  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textDark,
      ),
    );
  }
}

class AuthTextField extends StatelessWidget {
  final String hint;
  final String? label;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final IconData icon;
  final bool obscureText;
  final Widget? suffix;
  final TextEditingController? controller;

  const AuthTextField({
    super.key,
    required this.hint,
    this.label,
    this.keyboardType,
    this.textInputAction,
    required this.icon,
    this.obscureText = false,
    this.suffix,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.fieldBorder),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        obscureText: obscureText,
        style: TextStyle(fontSize: 15, color: AppColors.textDark),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.textGrey, fontSize: 15),
          prefixIcon: Icon(icon, color: AppColors.textGrey, size: 20),
          suffixIcon: suffix,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 4,
          ),
        ),
      ),
    );
  }
}

/// Marca de texto "Google"
class GoogleG extends StatelessWidget {
  const GoogleG({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text.rich(
      TextSpan(
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        children: [
          TextSpan(text: 'G', style: TextStyle(color: Color(0xFF4285F4))),
          TextSpan(text: 'o', style: TextStyle(color: Color(0xFFEA4335))),
          TextSpan(text: 'o', style: TextStyle(color: Color(0xFFFBBC05))),
          TextSpan(text: 'g', style: TextStyle(color: Color(0xFF4285F4))),
          TextSpan(text: 'l', style: TextStyle(color: Color(0xFF34A853))),
          TextSpan(text: 'e', style: TextStyle(color: Color(0xFFEA4335))),
        ],
      ),
    );
  }
}
