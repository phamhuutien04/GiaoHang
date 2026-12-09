import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class AuthenticatorLoginScreen extends StatefulWidget {
  const AuthenticatorLoginScreen({super.key, required this.challenge});

  final String challenge;

  @override
  State<AuthenticatorLoginScreen> createState() =>
      _AuthenticatorLoginScreenState();
}

class _AuthenticatorLoginScreenState extends State<AuthenticatorLoginScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  bool _expired = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy || _expired || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await AuthService().verifyLogin(
        challenge: widget.challenge,
        otpCode: _code.text,
      );
      if (mounted) Navigator.of(context).pop(user);
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _expired = error.code == 'MFA_EXPIRED';
        _error = error.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('Xác thực hai bước')),
          body: DecoratedBox(
            decoration: const BoxDecoration(gradient: AppGradients.background),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Icon(Icons.shield_outlined,
                                    size: 36, color: AppColors.accent),
                              ),
                              const SizedBox(height: 12),
                              Text('Nhập mã Authenticator',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall),
                              const SizedBox(height: 8),
                              const Text(
                                  'Mật khẩu đã được xác nhận. Mở ứng dụng Authenticator để lấy mã 6 số.'),
                              const SizedBox(height: 18),
                              TextFormField(
                                controller: _code,
                                autofocus: true,
                                enabled: !_busy && !_expired,
                                keyboardType: TextInputType.number,
                                autofillHints: const [
                                  AutofillHints.oneTimeCode
                                ],
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6)
                                ],
                                decoration: const InputDecoration(
                                    labelText: 'Mã xác thực'),
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _verify(),
                                validator: (value) =>
                                    value?.length == 6 ? null : 'Nhập đủ 6 số.',
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 12),
                                Text(_error!,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error)),
                              ],
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: _busy || _expired ? null : _verify,
                                child: Text(_busy
                                    ? 'Đang kiểm tra…'
                                    : 'Xác minh và đăng nhập'),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                child: const Text('Quay lại đăng nhập'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
