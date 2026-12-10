import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth_service.dart';
import '../../widgets/google_link_card.dart';
import 'admin_change_password_dialog.dart';

class AdminAuthenticatorSettings extends StatefulWidget {
  const AdminAuthenticatorSettings({super.key});

  @override
  State<AdminAuthenticatorSettings> createState() =>
      _AdminAuthenticatorSettingsState();
}

class _AdminAuthenticatorSettingsState
    extends State<AdminAuthenticatorSettings> {
  final _auth = AuthService();
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _otp = TextEditingController();
  late Future<Map<String, dynamic>> _status = _auth.authenticatorStatus();
  Map<String, dynamic>? _setup;
  bool? _enabled;
  bool _busy = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit(bool enabled) async {
    if (_busy || !_form.currentState!.validate()) return;
    final action = enabled
        ? 'disable'
        : _setup == null
            ? 'setup'
            : 'enable';
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final result = await _auth.changeAuthenticator(action, {
        if (action != 'enable') 'password': _password.text,
        if (action != 'setup') 'otpCode': _otp.text,
      });
      if (!mounted) return;
      setState(() {
        _password.clear();
        _otp.clear();
        if (action == 'setup') {
          _setup = result;
        } else {
          _setup = null;
          _enabled = result['enabled'] == true;
          _message = _enabled!
              ? 'Đã bật xác thực hai bước.'
              : 'Đã tắt xác thực hai bước.';
        }
      });
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _passwordCard(BuildContext context, bool enabled) => _settingsCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mật khẩu', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text('Cập nhật mật khẩu đăng nhập của tài khoản quản trị.'),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final message = await showDialog<String>(
                        context: context,
                        builder: (_) => AdminChangePasswordDialog(
                          authenticatorEnabled: enabled,
                        ),
                      );
                      if (!context.mounted || message == null) {
                        return;
                      }
                      setState(() {
                        _setup = null;
                        _password.clear();
                        _otp.clear();
                        _error = null;
                        _message = null;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(message)),
                      );
                    },
              icon: const Icon(Icons.lock_outline),
              label: const Text('Đổi mật khẩu'),
            ),
          ],
        ),
      );

  Widget _settingsCard(Widget child) => Card(
        margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _status,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _settingsCard(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${snapshot.error}'),
              TextButton(
                onPressed: () =>
                    setState(() => _status = _auth.authenticatorStatus()),
                child: const Text('Thử lại'),
              ),
            ]));
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();

          final enabled = _enabled ?? snapshot.data?['enabled'] == true;
          final setup = _setup;
          final authenticator = Form(
            key: _form,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Xác thực hai bước',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(enabled ? 'Đã bật' : 'Chưa bật'),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_message!),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              const SizedBox(height: 16),
              if (setup != null) ...[
                const Text('Quét QR bằng ứng dụng Authenticator.'),
                const SizedBox(height: 10),
                Semantics(
                  image: true,
                  label: 'Mã QR thiết lập Authenticator',
                  child: SizedBox.square(
                    dimension: 210,
                    child: CustomPaint(
                        painter:
                            _AuthenticatorQr(setup['qr'] as List<dynamic>)),
                  ),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Nhập khóa thiết lập thủ công'),
                  children: [
                    SelectableText(setup['manualKey'] as String),
                    const Text(
                        'Chọn loại dựa trên thời gian. Thiết lập hết hạn sau 10 phút.'),
                  ],
                ),
              ] else
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  enabled: !_busy,
                  decoration:
                      const InputDecoration(labelText: 'Mật khẩu hiện tại'),
                  validator: (value) =>
                      (value ?? '').isEmpty ? 'Nhập mật khẩu.' : null,
                ),
              if (setup != null || enabled) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _otp,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                      labelText: 'Mã 6 số từ Authenticator'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6)
                  ],
                  validator: (value) =>
                      value?.length == 6 ? null : 'Nhập đủ 6 số.',
                ),
              ],
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: [
                FilledButton(
                  onPressed: _busy ? null : () => _submit(enabled),
                  child: Text(_busy
                      ? 'Đang xử lý…'
                      : enabled
                          ? 'Tắt xác thực hai bước'
                          : setup == null
                              ? 'Thiết lập Authenticator'
                              : 'Xác nhận và bật'),
                ),
                if (setup != null)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _setup = null;
                              _error = null;
                              _otp.clear();
                            }),
                    child: const Text('Tạo lại mã QR'),
                  ),
              ]),
            ]),
          );
          return LayoutBuilder(
            builder: (context, constraints) {
              const gap = 16.0;
              final width = constraints.maxWidth.clamp(0.0, 1100.0).toDouble();
              final cardWidth = width >= 640 ? (width - gap) / 2 : width;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(
                      width: cardWidth, child: _settingsCard(authenticator)),
                  SizedBox(
                      width: cardWidth, child: _passwordCard(context, enabled)),
                  SizedBox(width: cardWidth, child: const GoogleLinkCard()),
                ],
              );
            },
          );
        },
      );
}

class _AuthenticatorQr extends CustomPainter {
  const _AuthenticatorQr(this.rows);
  final List<dynamic> rows;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / (rows.length + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final black = Paint()..color = Colors.black;
    for (final (y, raw) in rows.indexed) {
      final row = raw as List<dynamic>;
      for (final (x, filled) in row.indexed) {
        if (filled == true) {
          final left = ((x + 4) * cell).roundToDouble();
          final top = ((y + 4) * cell).roundToDouble();
          final right = ((x + 5) * cell).roundToDouble();
          final bottom = ((y + 5) * cell).roundToDouble();
          canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), black);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_AuthenticatorQr oldDelegate) => oldDelegate.rows != rows;
}
