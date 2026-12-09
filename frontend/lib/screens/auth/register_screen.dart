import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../dashboard/dashboard_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _license = TextEditingController();
  final _vehiclePlate = TextEditingController();
  String _registrationType = 'customer';
  String _vehicleType = 'motorbike';
  final _auth = AuthService();
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _loading = false;

  String? _validateDriverField(String? value, int limit, String message) {
    final text = value?.trim() ?? '';
    return text.isEmpty || text.length > limit ? message : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    _license.dispose();
    _vehiclePlate.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    final isDriver = _registrationType == 'driver';
    setState(() => _loading = true);
    try {
      final user = await _auth.register(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        phone: _phone.text,
        registerAsAdmin: _registrationType == 'admin',
        driverApplication: isDriver ? {
          'licenseNumber': _license.text.trim(),
          'vehicleType': _vehicleType,
          'vehiclePlate': _vehiclePlate.text.trim(),
        } : null,
      );
      if (!mounted) return;
      if (isDriver) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Đã gửi hồ sơ shipper. Vui lòng chờ quản trị viên duyệt.'),
        ));
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => DashboardScreen(user: user)),
        (_) => false,
      );
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(error.message)),
          ]),
          backgroundColor: AppColors.surfaceElevated,
        ));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Column(
            children: [
              // ── Top Bar ──────────────────────────────────────────
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: AppDeco.card(radius: 12),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textSecondary, size: 18),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Tạo tài khoản',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Form ─────────────────────────────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // heading
                          Text(
                            'Tham gia ShipMatch AI',
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Nhập thông tin để tạo tài khoản.',
                            style: GoogleFonts.inter(
                                color: AppColors.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 28),

                          // ─ Thông tin cơ bản ─
                          _sectionHeader('THÔNG TIN CÁ NHÂN',
                              Icons.person_outline_rounded),
                          const SizedBox(height: 14),

                          const FieldLabel('HỌ VÀ TÊN'),
                          TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary, fontSize: 14),
                            decoration: const InputDecoration(
                              hintText: 'Nguyễn Văn An',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) {
                              final n = v?.trim() ?? '';
                              if (n.isEmpty) return 'Vui lòng nhập họ tên.';
                              if (n.length > 120)
                                return 'Họ tên tối đa 120 ký tự.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          const FieldLabel('EMAIL'),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary, fontSize: 14),
                            decoration: const InputDecoration(
                              hintText: 'name@example.com',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                            validator: (v) {
                              final e = v?.trim() ?? '';
                              if (e.isEmpty) return 'Vui lòng nhập email.';
                              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                  .hasMatch(e))
                                return 'Email chưa đúng định dạng.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          const FieldLabel('SỐ ĐIỆN THOẠI'),
                          TextFormField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary, fontSize: 14),
                            decoration: const InputDecoration(
                              hintText: '09xx xxx xxx',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (v) {
                              final p = v?.trim() ?? '';
                              if (!RegExp(r'^[+0-9() .-]{8,24}$').hasMatch(p))
                                return 'Số điện thoại không hợp lệ.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 28),

                          // ─ Mật khẩu ─
                          _sectionHeader('LOẠI TÀI KHOẢN', Icons.badge_outlined),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: _registrationType,
                            decoration: const InputDecoration(labelText: 'Đăng ký với vai trò'),
                            items: const [
                              DropdownMenuItem(value: 'customer', child: Text('Khách hàng')),
                              DropdownMenuItem(value: 'driver', child: Text('Shipper')),
                              DropdownMenuItem(value: 'admin', child: Text('Quản trị viên')),
                            ],
                            onChanged: _loading ? null : (value) {
                              if (value != null) setState(() => _registrationType = value);
                            },
                          ),
                          if (_registrationType == 'driver') ...[
                            const SizedBox(height: 12),
                            const Text('Hồ sơ cần được duyệt trước khi bạn nhận đơn.'),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _license,
                              decoration: const InputDecoration(labelText: 'Số giấy phép lái xe'),
                              validator: (value) => _validateDriverField(
                                  value, 50, 'Vui lòng nhập số giấy phép lái xe hợp lệ.'),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              initialValue: _vehicleType,
                              decoration: const InputDecoration(labelText: 'Loại phương tiện'),
                              items: const [
                                DropdownMenuItem(value: 'motorbike', child: Text('Xe máy')),
                                DropdownMenuItem(value: 'car', child: Text('Ô tô')),
                                DropdownMenuItem(value: 'van', child: Text('Xe van')),
                                DropdownMenuItem(value: 'truck', child: Text('Xe tải')),
                                DropdownMenuItem(value: 'other', child: Text('Khác')),
                              ],
                              onChanged: _loading ? null : (value) {
                                if (value != null) setState(() => _vehicleType = value);
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _vehiclePlate,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(labelText: 'Biển số xe'),
                              validator: (value) => _validateDriverField(
                                  value, 20, 'Vui lòng nhập biển số xe hợp lệ.'),
                            ),
                          ],
                          const SizedBox(height: 28),
                          _sectionHeader('BẢO MẬT', Icons.shield_outlined),
                          const SizedBox(height: 14),

                          const FieldLabel('MẬT KHẨU'),
                          TextFormField(
                            controller: _password,
                            obscureText: _hidePassword,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Ít nhất 8 ký tự',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                    () => _hidePassword = !_hidePassword),
                                icon: Icon(_hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty)
                                return 'Vui lòng nhập mật khẩu.';
                              if (v.length < 8)
                                return 'Mật khẩu cần ít nhất 8 ký tự.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          const FieldLabel('XÁC NHẬN MẬT KHẨU'),
                          TextFormField(
                            controller: _confirm,
                            obscureText: _hideConfirm,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _register(),
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Nhập lại mật khẩu',
                              prefixIcon: const Icon(Icons.lock_reset_outlined),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                    () => _hideConfirm = !_hideConfirm),
                                icon: Icon(_hideConfirm
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (v) => v != _password.text
                                ? 'Mật khẩu xác nhận chưa khớp.'
                                : null,
                          ),
                          const SizedBox(height: 32),

                          GlowButton(
                            label: 'Tạo tài khoản',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: _loading ? null : _register,
                            isLoading: _loading,
                          ),
                          const SizedBox(height: 20),

                          // ── Divider ──────────────────────────── 
                          Row(children: [
                            Expanded(child: Divider(color: AppColors.textMuted.withValues(alpha: .3))),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Text('hoặc', style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 12)),
                            ),
                            Expanded(child: Divider(color: AppColors.textMuted.withValues(alpha: .3))),
                          ]),
                          const SizedBox(height: 20),

                          // ── Google Sign In ────────────────────── 
                          Container(
                            decoration: BoxDecoration(
                              gradient: AppGradients.card,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.textMuted.withValues(alpha: .2)),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _loading ? null : () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Tính năng đang phát triển')),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Image.network(
                                        'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                        width: 20, height: 20,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, size: 24, color: AppColors.accent),
                                      ),
                                      const SizedBox(width: 12),
                                      Text('Đăng ký bằng Google',
                                        style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),
                          Center(
                            child: Text(
                              'Bạn có thể thêm địa chỉ nhận hàng sau khi đăng ký.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  height: 1.5),
                            ),
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) => Row(children: [
        Container(
          width: 30,
          height: 30,
          decoration:
              AppDeco.iconBox(AppColors.accent.withValues(alpha: .15), radius: 8),
          child: Icon(icon, color: AppColors.accent, size: 15),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.inter(
            color: AppColors.accent,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ]);
}
