import 'package:flutter/material.dart';
import '../constants/atryum_typography.dart';
import '../widgets/atryum_controls.dart';
import '../widgets/atryum_glass.dart';

import '../services/auth_service.dart';
import '../services/auth_storage_service.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'El correo es obligatorio';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Ingresa un correo válido';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'La contraseña es obligatoria';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final result = await AuthService.signin(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      await AuthStorageService.saveToken(result.token);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeScreen(
            user: result.user,
            profile: result.profile,
            token: result.token,
          ),
        ),
      );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _goToRegister() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
  }

  void _goToForgotPassword() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = AtryumGlass(context);
    final primary = glass.primaryAction(
      theme.filledButtonTheme.style ?? const ButtonStyle(),
    );
    final surface = glass.surface(selected: true);
    final shape = surface.shape as StadiumBorder;
    final rim = shape.side;
    final softGlass = ShapeDecoration(
      color: surface.color,
      shape: shape.copyWith(
        side: rim.copyWith(
          color: rim.color.withValues(
            alpha: rim.color.a * (glass.style.dark ? .42 : .65),
          ),
        ),
      ),
    );
    return AtryumScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AtryumExploreLogo(width: 92.5)),
                    const SizedBox(height: 20),
                    Text(
                      'Todo el mundo de la danza\nen un solo lugar.',
                      style: AtryumTypography.body(
                        19 * .9,
                      ).copyWith(height: 1.34),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    _LoginField(
                      label: 'Correo electrónico',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 14),
                    _LoginField(
                      label: 'Contraseña',
                      controller: _passwordController,
                      obscureText: !_showPassword,
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Ocultar contraseña'
                            : 'Mostrar contraseña',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: 48,
                        ),
                        icon: CustomPaint(
                          size: const Size.square(18),
                          painter: _VisibilityPainter(
                            theme.colorScheme.onSurfaceVariant,
                            _showPassword,
                          ),
                        ),
                      ),
                      validator: _validatePassword,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: glass.highContrast
                          ? primary
                          : primary.copyWith(
                              backgroundBuilder: (_, states, child) =>
                                  states.contains(WidgetState.disabled)
                                  ? child!
                                  : Ink(decoration: softGlass, child: child),
                            ),
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Iniciar sesión'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurfaceVariant,
                        textStyle: AtryumTypography.body(
                          14,
                        ).apply(fontSizeFactor: .95),
                      ),
                      onPressed: _isLoading ? null : _goToForgotPassword,
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      style: TextButton.styleFrom(
                        textStyle: AtryumTypography.control(
                          14,
                        ).apply(fontSizeFactor: .95),
                      ),
                      onPressed: _isLoading ? null : _goToRegister,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '¿No tienes una cuenta? ',
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const TextSpan(
                              text: 'Regístrate',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginField extends StatefulWidget {
  const _LoginField({
    required this.label,
    required this.controller,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  State<_LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<_LoginField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = theme.colorScheme.primary;
    final top = dark ? const Color(0xb0373a40) : const Color(0xebffffff);
    final bottom = dark ? const Color(0xca202226) : const Color(0xbce8edf2);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              if (dark) Color.alphaBlend(const Color(0x0affffff), top),
              Color.lerp(top, tint, _focused ? .12 : 0)!,
              bottom,
            ],
            stops: dark ? const [0, .22, 1] : null,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .36 : .084),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            if (_focused)
              BoxShadow(color: tint.withValues(alpha: .18), blurRadius: 14),
          ],
        ),
        child: TextFormField(
          controller: widget.controller,
          keyboardType: widget.keyboardType,
          obscureText: widget.obscureText,
          validator: widget.validator,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            constraints: const BoxConstraints(minHeight: 48),
            labelText: widget.label,
            suffixIcon: widget.suffixIcon,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}

class _VisibilityPainter extends CustomPainter {
  const _VisibilityPainter(this.color, this.visible);
  final Color color;
  final bool visible;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;
    final eye = Path()
      ..moveTo(1, 9)
      ..quadraticBezierTo(9, -1, 17, 9)
      ..quadraticBezierTo(9, 19, 1, 9)
      ..close();
    canvas.drawPath(eye, pen);
    canvas.drawCircle(const Offset(9, 9), 2.1, pen);
    if (visible) canvas.drawLine(const Offset(2, 2), const Offset(16, 16), pen);
  }

  @override
  bool shouldRepaint(_VisibilityPainter old) =>
      old.color != color || old.visible != visible;
}
