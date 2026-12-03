import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _mobileAuthRedirect =
      'com.trustmek7.horas_y_tareas://login-callback';
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _busy = false;
  bool _sendingRecovery = false;
  bool _showPassword = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
      _error = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (_registering) {
        await auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          emailRedirectTo: kIsWeb ? Uri.base.origin : _mobileAuthRedirect,
          data: {'full_name': _fullName.text.trim()},
        );
        if (!mounted) return;
        setState(
          () => _message = 'Cuenta lista. Tu espacio ya puede sincronizarse.',
        );
      } else {
        await auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No pudimos conectar. Revisa tu internet e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendPasswordRecovery() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Escribe tu correo para enviarte el enlace.');
      return;
    }
    setState(() {
      _sendingRecovery = true;
      _message = null;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: kIsWeb ? Uri.base.origin : _mobileAuthRedirect,
      );
      if (mounted) {
        setState(() {
          _message = 'Si el correo está registrado, recibirás un enlace para cambiar la contraseña.';
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pudimos enviar el enlace. Revisa tu conexión e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _sendingRecovery = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final padding = wide ? 24.0 : 14.0;
          final availableWidth = (constraints.maxWidth - padding * 2).clamp(
            0.0,
            double.infinity,
          );
          final maxContentWidth = wide
              ? constraints.maxWidth >= 1440
                    ? 1120.0
                    : 920.0
              : 560.0;
          final contentWidth = availableWidth
              .clamp(0.0, maxContentWidth)
              .toDouble();
          return SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxContentWidth,
                minHeight: (constraints.maxHeight - padding * 2).clamp(
                  0,
                  double.infinity,
                ),
              ),
              child: Center(
                child: SizedBox(
                  width: contentWidth,
                  child: wide
                      ? Row(
                          children: [
                            const Expanded(flex: 11, child: _WelcomePanel()),
                            const SizedBox(width: 26),
                            Expanded(flex: 9, child: _buildFormPanel()),
                          ],
                        )
                      : Column(
                          children: [
                            const _WelcomePanel(compact: true),
                            const SizedBox(height: 14),
                            _buildFormPanel(),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFormPanel() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 19 : 28,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _registering ? 'Crea tu espacio' : 'Qué bueno verte',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              _registering
                  ? 'Guarda tu progreso y continúa desde cualquier dispositivo.'
                  : 'Inicia sesión para continuar con tus tareas.',
              style: const TextStyle(color: AppColors.muted, height: 1.5),
            ),
            const SizedBox(height: 20),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  if (_registering) ...[
                    TextFormField(
                      controller: _fullName,
                      keyboardType: TextInputType.name,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      decoration: const InputDecoration(
                        labelText: 'Nombres y apellidos',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) {
                        if (_registering && (value?.trim().isEmpty ?? true)) {
                          return 'Escribe tu nombre.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty || !email.contains('@')) {
                        return 'Escribe un correo válido.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autofillHints: _registering
                        ? const [AutofillHints.newPassword]
                        : const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                      ),
                    ),
                    validator: (value) {
                      final password = value ?? '';
                      if (password.length < 6) {
                        return 'Usa al menos 6 caracteres.';
                      }
                      return null;
                    },
                  ),
                  if (!_registering) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: (_busy || _sendingRecovery)
                            ? null
                            : _sendPasswordRecovery,
                        child: _sendingRecovery
                            ? const Text('Enviando enlace…')
                            : const Text('Olvidé mi contraseña'),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _MessageBox(text: _error!, isError: true),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    _MessageBox(text: _message!, isError: false),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _registering
                                  ? Icons.arrow_forward_rounded
                                  : Icons.login_rounded,
                            ),
                      label: Text(
                        _busy
                            ? 'Un momento…'
                            : _registering
                            ? 'Crear cuenta'
                            : 'Iniciar sesión',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () {
                        _formKey.currentState?.reset();
                        setState(() {
                          _registering = !_registering;
                          _error = null;
                          _message = null;
                        });
                      },
                child: Text(
                  _registering
                      ? 'Ya tengo cuenta · Iniciar sesión'
                      : '¿Primera vez aquí? · Crear cuenta',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 205 : 420),
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF214C3B), AppColors.ink],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: Container(
              width: compact ? 150 : 290,
              height: compact ? 150 : 290,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.lime.withValues(alpha: .09),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(compact ? 22 : 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.lime,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.hourglass_bottom_rounded,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Text(
                      'Ritmia',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  compact
                      ? 'Dale forma a tu semana.'
                      : 'Tu tiempo también cuenta.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 27 : 38,
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  'Organiza tus entregas, registra cada sesión de estudio y mira cómo avanza tu esfuerzo.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .76),
                    height: 1.55,
                    fontSize: 14,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(height: 30),
                  const _MiniStudyCard(),
                  const SizedBox(height: 4),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStudyCard extends StatelessWidget {
  const _MiniStudyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.timer_outlined, color: AppColors.ink),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pequeños bloques, grandes avances',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Un registro claro para cada sesión.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.north_east_rounded, color: AppColors.lime, size: 18),
        ],
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.coral : AppColors.green;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, height: 1.4, fontSize: 13),
      ),
    );
  }
}
