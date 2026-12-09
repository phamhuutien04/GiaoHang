import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth_service.dart';

class AdminChangePasswordDialog extends StatefulWidget {
  const AdminChangePasswordDialog({
    super.key,
    required this.authenticatorEnabled,
  });

  final bool authenticatorEnabled;

  @override
  State<AdminChangePasswordDialog> createState() =>
      _AdminChangePasswordDialogState();
}

class _AdminChangePasswordDialogState extends State<AdminChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  final _otp = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirmation.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await AuthService().changeAdminPassword(
        currentPassword: _current.text,
        newPassword: _next.text,
        otpCode: widget.authenticatorEnabled ? _otp.text : null,
      );
      if (mounted) Navigator.of(context).pop(result['message'] as String);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _passwordField(
    TextEditingController controller,
    String label,
    String autofillHint,
    String? Function(String) validate, {
    String? helperText,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          enabled: !_busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [autofillHint],
          decoration: InputDecoration(
            labelText: label,
            helperText: helperText,
            helperMaxLines: 3,
          ),
          validator: (value) => validate(value ?? ''),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: AlertDialog(
          scrollable: true,
          title: const Text('Đổi mật khẩu'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: _form,
              child: AutofillGroup(
                onDisposeAction: AutofillContextAction.cancel,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _passwordField(
                        _current,
                        'Mật khẩu hiện tại',
                        AutofillHints.password,
                        (value) =>
                            value.isEmpty ? 'Nhập mật khẩu hiện tại.' : null),
                    _passwordField(
                        _next, 'Mật khẩu mới', AutofillHints.newPassword,
                        (value) {
                      if (value.runes.length < 8 ||
                          utf8.encode(value).length > 72) {
                        return 'Cần ít nhất 8 ký tự và tối đa 72 byte.';
                      }
                      return null;
                    },
                        helperText:
                            r'8–72 ký tự, gồm chữ hoa, chữ thường, số và ký tự trong @$!%*?&.'),
                    _passwordField(
                        _confirmation,
                        'Nhập lại mật khẩu mới',
                        AutofillHints.newPassword,
                        (value) => value == _next.text
                            ? null
                            : 'Mật khẩu nhập lại chưa khớp.'),
                    if (widget.authenticatorEnabled)
                      TextFormField(
                        controller: _otp,
                        enabled: !_busy,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Mã 6 số từ Authenticator',
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        validator: (value) =>
                            value?.length == 6 ? null : 'Nhập đủ 6 số.',
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Đang lưu…' : 'Lưu mật khẩu'),
            ),
          ],
        ),
      );
}
