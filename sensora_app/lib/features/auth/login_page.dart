import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/supabase/auth_service.dart';

part 'widgets/login_widgets.dart';

enum _AuthMode { signIn, signUp }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.authService});

  final AuthService authService;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  bool _submitting = false;

  bool get _isSignUp => _mode == _AuthMode.signUp;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (_submitting || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _submitting = true);

    try {
      if (_isSignUp) {
        final response = await widget.authService.signUp(
          email: _emailController.text,
          password: _passwordController.text,
        );
        if (!mounted) {
          return;
        }

        if (response.session == null) {
          _showMessage(
            'Conta criada. Confira seu e-mail para confirmar o cadastro e depois entre no Senulora.',
          );
          setState(() => _mode = _AuthMode.signIn);
        } else {
          _showMessage('Conta criada com sucesso.');
        }
      } else {
        await widget.authService.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(widget.authService.friendlyMessage(error), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _showMessage(
        'Digite seu e-mail antes de solicitar a recuperação.',
        isError: true,
      );
      return;
    }

    try {
      await widget.authService.sendPasswordReset(email);
      if (mounted) {
        _showMessage('Enviamos as instruções de recuperação para $email.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(widget.authService.friendlyMessage(error), isError: true);
      }
    }
  }

  void _switchMode() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _mode = _isSignUp ? _AuthMode.signIn : _AuthMode.signUp;
      _confirmPasswordController.clear();
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.danger : AppColors.textPrimary,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom > 0 ? 20 : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _Brand(),
                                const Spacer(),
                                Text(
                                  _isSignUp ? 'CRIAR CONTA' : 'BOAS-VINDAS',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.8,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _isSignUp
                                      ? 'Comece a monitorar\nseu ambiente.'
                                      : 'Seu ambiente,\nem um só lugar.',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineMedium,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _isSignUp
                                      ? 'Crie sua conta Senulora. O acesso será protegido pelo Supabase Auth.'
                                      : 'Entre para monitorar seus espaços e consultar o histórico dos sensores.',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 30),
                                const _FieldLabel('E-mail'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: const InputDecoration(
                                    hintText: 'voce@exemplo.com',
                                  ),
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty || !text.contains('@')) {
                                      return 'Digite um e-mail válido.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),
                                const _FieldLabel('Senha'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: _isSignUp
                                      ? TextInputAction.next
                                      : TextInputAction.done,
                                  autofillHints: _isSignUp
                                      ? const [AutofillHints.newPassword]
                                      : const [AutofillHints.password],
                                  onFieldSubmitted: _isSignUp
                                      ? null
                                      : (_) => _submit(),
                                  decoration: InputDecoration(
                                    hintText: 'Digite sua senha',
                                    suffixIcon: TextButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      child: Text(
                                        _obscurePassword
                                            ? 'Mostrar'
                                            : 'Ocultar',
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    final password = value ?? '';
                                    if (password.isEmpty) {
                                      return 'Digite uma senha.';
                                    }
                                    if (_isSignUp && password.length < 6) {
                                      return 'Use pelo menos 6 caracteres.';
                                    }
                                    return null;
                                  },
                                ),
                                if (_isSignUp) ...[
                                  const SizedBox(height: 18),
                                  const _FieldLabel('Confirmar senha'),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _confirmPasswordController,
                                    obscureText: _obscureConfirmation,
                                    textInputAction: TextInputAction.done,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      hintText: 'Digite novamente',
                                      suffixIcon: TextButton(
                                        onPressed: () => setState(
                                          () => _obscureConfirmation =
                                              !_obscureConfirmation,
                                        ),
                                        child: Text(
                                          _obscureConfirmation
                                              ? 'Mostrar'
                                              : 'Ocultar',
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value != _passwordController.text) {
                                        return 'As senhas não coincidem.';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                if (!_isSignUp) ...[
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _submitting
                                          ? null
                                          : _resetPassword,
                                      child: const Text('Esqueci a senha'),
                                    ),
                                  ),
                                ] else
                                  const SizedBox(height: 18),
                                SizedBox(
                                  height: 52,
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.textPrimary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: _submitting ? null : _submit,
                                    child: _submitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                _isSignUp
                                                    ? 'Criar conta'
                                                    : 'Entrar',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              const Icon(
                                                Icons.arrow_forward,
                                                size: 16,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: _submitting ? null : _switchMode,
                                  child: Text(
                                    _isSignUp
                                        ? 'Já tenho uma conta'
                                        : 'Ainda não tenho conta',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'No mobile, sua sessão permanece salva no dispositivo até você usar “Sair”.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 10,
                                    height: 1.4,
                                  ),
                                ),
                                const Spacer(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
