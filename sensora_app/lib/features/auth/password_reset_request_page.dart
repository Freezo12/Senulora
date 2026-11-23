import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/supabase/auth_service.dart';

/// Solicita o e-mail de recuperação, sem alterar a senha no aplicativo.
/// A redefinição propriamente dita acontece no site Senulora.
class PasswordResetRequestPage extends StatefulWidget {
  const PasswordResetRequestPage({
    super.key,
    required this.authService,
    this.initialEmail = '',
  });

  final AuthService authService;
  final String initialEmail;

  @override
  State<PasswordResetRequestPage> createState() =>
      _PasswordResetRequestPageState();
}

class _PasswordResetRequestPageState extends State<PasswordResetRequestPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_sending || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.authService.sendPasswordReset(_email.text.trim());
      if (!mounted) {
        return;
      }
      setState(() => _sent = true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = widget.authService.friendlyMessage(error));
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Recuperar acesso')),
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.mark_email_read_outlined,
                          color: AppColors.primary, size: 48),
                      const SizedBox(height: 20),
                      Text('Recuperar sua senha',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      const Text(
                        'Informe seu e-mail. Enviaremos um link para redefinir '
                        'sua senha no site oficial do Senulora.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary,
                            height: 1.5),
                      ),
                      const SizedBox(height: 24),
                      if (_sent) ...[
                        const Icon(Icons.check_circle_outline,
                            color: AppColors.primary, size: 34),
                        const SizedBox(height: 10),
                        const Text(
                          'Se existir uma conta com esse endereço, você '
                          'receberá as instruções por e-mail. Confira '
                          'também a pasta de spam.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Voltar ao login'),
                        ),
                      ] else ...[
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'E-mail',
                            hintText: 'voce@exemplo.com',
                          ),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            if (email.isEmpty || !email.contains('@') ||
                                !email.split('@').last.contains('.')) {
                              return 'Informe um e-mail válido.';
                            }
                            return null;
                          },
                          onFieldSubmitted: (_) => _send(),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!, style:
                              const TextStyle(color: AppColors.danger)),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _sending ? null : _send,
                          child: _sending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Enviar link de recuperação'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
