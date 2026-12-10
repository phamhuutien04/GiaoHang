import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../services/auth_service.dart';
import '../../services/google_sign_in_helper.dart';
import 'authenticator_login_screen.dart';
import 'register_screen.dart';
import '../dashboard/dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialError});
  final String? initialError;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  bool _loading = false;
  final _auth = AuthService();
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();
    if (widget.initialError != null && widget.initialError!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showError(widget.initialError!);
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result =
          await _auth.beginLogin(email: _email.text, password: _password.text);
      if (!mounted) return;
      Map<String, dynamic>? user;
      if (result['requiresOtp'] == true && result['challenge'] is String) {
        _password.clear();
        user = await Navigator.of(context).push<Map<String, dynamic>>(
          MaterialPageRoute(
              builder: (_) => AuthenticatorLoginScreen(
                    challenge: result['challenge'] as String,
                  )),
        );
      } else {
        user = result['user'] as Map<String, dynamic>;
      }
      if (!mounted || user == null) return;
      final signedInUser = user;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
            builder: (_) => DashboardScreen(user: signedInUser)),
        (_) => false,
      );
    } on AuthException catch (e) {
      if (mounted) _showError(e.message);
    } catch (_) {
      if (mounted)
        _showError('Đăng nhập xong nhưng chưa mở được trang chủ. Thử lại.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.error_outline, color: AppColors.error, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(msg)),
      ]),
      backgroundColor: AppColors.surfaceElevated,
    ));
  }

  Future<void> _loginWithGoogle() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final user = await signInWithGoogle(context, auth: _auth);
      if (!mounted || user == null) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => DashboardScreen(user: user)),
        (_) => false,
      );
    } on AuthException catch (e) {
      if (mounted) _showError(e.message);
    } catch (_) {
      if (mounted) _showError('Đăng nhập Google thất bại. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final emailCtrl = TextEditingController(text: _email.text.trim());
    final response = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => _ForgotPasswordDialog(emailCtrl: emailCtrl),
    );
    emailCtrl.dispose();
    if (!mounted || response == null) return;
    final token = response['developmentToken'];
    if (token is! String) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Yêu cầu đã nhận. Cần cấu hình SMTP để gửi email khôi phục.')));
      return;
    }
    final resetToken = TextEditingController(text: token);
    final password = TextEditingController();
    final reset = await showDialog<bool>(
        context: context,
        builder: (dialogContext) =>
            _ResetPasswordDialog(resetToken: resetToken, password: password));
    resetToken.dispose();
    password.dispose();
    if (reset == true && mounted)
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã đổi mật khẩu thành công!')));
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final wide = screenWidth >= 900;

    final formContent = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Brand & Theme Toggle ───────────────
          Row(
            children: [
              Expanded(
                child: wide
                    ? Text(
                        'Đăng nhập hệ thống',
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -.3,
                        ),
                      )
                    : const _LoginBrand(),
              ),
              const ThemeToggleButton(),
            ],
          ),
          SizedBox(height: wide ? 8 : 34),

          if (!wide) ...[
            Text(
              'Chào mừng trở lại',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            'Dành cho Khách hàng, Shipper, Người bán hàng & Quản trị viên.',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 28),

          // ── Email ──────────────────────────────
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
            validator: _validateEmail,
          ),
          const SizedBox(height: 18),

          // ── Password ───────────────────────────
          const FieldLabel('MẬT KHẨU'),
          TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _login(),
            style: GoogleFonts.inter(
                color: AppColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Nhập mật khẩu',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
              ),
            ),
            validator: (v) =>
                v == null || v.isEmpty ? 'Vui lòng nhập mật khẩu.' : null,
          ),

          // ── Forgot password ────────────────────
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading ? null : _forgotPassword,
              child: Text(
                'Quên mật khẩu?',
                style: GoogleFonts.inter(
                  color: AppColors.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Login Button ───────────────────────
          GlowButton(
            label: 'Đăng nhập',
            icon: Icons.arrow_forward_rounded,
            onPressed: _loading ? null : _login,
            isLoading: _loading,
          ),
          const SizedBox(height: 22),

          // ── Divider ────────────────────────────
          Row(children: [
            Expanded(
                child: Divider(
                    color: AppColors.textMuted.withValues(alpha: .3))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text('hoặc',
                  style: GoogleFonts.inter(
                      color: AppColors.textMuted, fontSize: 12)),
            ),
            Expanded(
                child: Divider(
                    color: AppColors.textMuted.withValues(alpha: .3))),
          ]),
          const SizedBox(height: 16),

          // ── Google Login ───────────────────────
          OutlinedButton(
            onPressed: _loading ? null : _loginWithGoogle,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              side: BorderSide(color: AppColors.textMuted.withValues(alpha: .3)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              backgroundColor: AppColors.surfaceElevated,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.g_mobiledata_rounded,
                    size: 26, color: Color(0xFFEA4335)),
                const SizedBox(width: 8),
                Text(
                  'Đăng nhập bằng Google',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Register Link ──────────────────────
          OutlineGlowButton(
            label: 'Tạo tài khoản mới',
            icon: Icons.person_add_alt_1_outlined,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            ),
          ),
          const SizedBox(height: 24),

          // ── Footer ─────────────────────────────
          Center(
            child: Text(
              '© 2026 ShipMatch AI · Giao hàng thông minh',
              style: GoogleFonts.inter(
                  color: AppColors.textMuted, fontSize: 11),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 36 : 20,
                  vertical: 28,
                ),
                child: wide
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 980),
                        child: Container(
                          decoration: AppDeco.card(radius: 26),
                          clipBehavior: Clip.antiAlias,
                          child: SizedBox(
                            height: 700,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Container(
                                    padding: const EdgeInsets.all(40),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF0A2444),
                                          Color(0xFF0F3D6E),
                                          Color(0xFF0072FF),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const _LoginBrand(lightText: true),
                                        const SizedBox(height: 36),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Nền tảng giao hàng &\nđiều phối thông minh',
                                              style: GoogleFonts.inter(
                                                color: Colors.white,
                                                fontSize: 28,
                                                fontWeight: FontWeight.w900,
                                                height: 1.2,
                                                letterSpacing: -.4,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            Text(
                                              'Kết nối liền mạch giữa Khách hàng, Shipper, Gian hàng Đồ ăn và Quản trị hệ thống trên cùng một nền tảng.',
                                              style: GoogleFonts.inter(
                                                color: Colors.white
                                                    .withValues(alpha: .82),
                                                fontSize: 13.5,
                                                height: 1.5,
                                              ),
                                            ),
                                            const SizedBox(height: 24),
                                            for (final item in const [
                                              (
                                                Icons.local_shipping_rounded,
                                                'Giao hàng · Đặt xe máy · Đồ ăn nhanh'
                                              ),
                                              (
                                                Icons.map_rounded,
                                                'Theo dõi hành trình & ảnh minh chứng GPS'
                                              ),
                                              (
                                                Icons.account_balance_wallet_rounded,
                                                'Ví điện tử, Xu thưởng & hỗ trợ CSKH 24/7'
                                              ),
                                            ])
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 12),
                                                child: Row(
                                                  children: [
                                                    Container(
                                                      width: 32,
                                                      height: 32,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white
                                                            .withValues(
                                                                alpha: .16),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(10),
                                                      ),
                                                      child: Icon(item.$1,
                                                          color: Colors.white,
                                                          size: 17),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Text(
                                                        item.$2,
                                                        style:
                                                            GoogleFonts.inter(
                                                          color: Colors.white,
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 20),
                                        Text(
                                          'ShipMatch AI · Web & Android',
                                          style: GoogleFonts.inter(
                                            color: Colors.white
                                                .withValues(alpha: .65),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 5,
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.all(40),
                                    child: formContent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: AppDeco.card(radius: 22),
                          child: formContent,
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

String? _validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Vui lòng nhập email.';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))
    return 'Email chưa đúng định dạng.';
  return null;
}

// ─── Brand Header ──────────────────────────────────────────────────────────────
class _LoginBrand extends StatelessWidget {
  const _LoginBrand({this.lightText = false});
  final bool lightText;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withValues(alpha: .35),
                blurRadius: 16,
                offset: const Offset(0, 5),
              )
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/images/app_logo.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              decoration: BoxDecoration(gradient: AppGradients.accent),
              child: const Icon(Icons.local_shipping_rounded,
                  color: Colors.white, size: 26),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ShipMatch',
              style: GoogleFonts.inter(
                color: lightText ? Colors.white : AppColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -.5,
              ),
            ),
            Text(
              'AI DELIVERY PLATFORM',
              style: GoogleFonts.inter(
                color: lightText ? Colors.white70 : AppColors.accent,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
      ]);
}

// ─── Forgot Password Dialog ────────────────────────────────────────────────────
class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.emailCtrl});
  final TextEditingController emailCtrl;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _auth = AuthService();
  bool _loading = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          'Khôi phục mật khẩu',
          style: GoogleFonts.inter(
              color: AppColors.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nhập email đăng ký để nhận hướng dẫn đặt lại mật khẩu.',
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: widget.emailCtrl,
              keyboardType: TextInputType.emailAddress,
              style: GoogleFonts.inter(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Email đăng ký'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hủy',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          GlowButton(
            label: 'Tiếp tục',
            onPressed: _loading
                ? null
                : () async {
                    if (_validateEmail(widget.emailCtrl.text) != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Nhập email hợp lệ.')));
                      return;
                    }
                    setState(() => _loading = true);
                    try {
                      final result =
                          await _auth.forgotPassword(widget.emailCtrl.text);
                      if (context.mounted) Navigator.pop(context, result);
                    } on AuthException catch (e) {
                      if (context.mounted)
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                    } finally {
                      if (mounted) setState(() => _loading = false);
                    }
                  },
            isLoading: _loading,
            width: 110,
            height: 42,
          ),
        ],
      );
}

// ─── Reset Password Dialog ─────────────────────────────────────────────────────
class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog(
      {required this.resetToken, required this.password});
  final TextEditingController resetToken;
  final TextEditingController password;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _auth = AuthService();
  bool _loading = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Đặt lại mật khẩu',
            style: GoogleFonts.inter(
                color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: widget.resetToken,
              style: GoogleFonts.inter(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Mã đặt lại'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: widget.password,
              obscureText: true,
              style: GoogleFonts.inter(color: AppColors.textPrimary),
              decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Hủy',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          GlowButton(
            label: 'Đổi mật khẩu',
            onPressed: _loading
                ? null
                : () async {
                    setState(() => _loading = true);
                    try {
                      await _auth.resetPassword(
                          widget.resetToken.text, widget.password.text);
                      if (context.mounted) Navigator.pop(context, true);
                    } on AuthException catch (e) {
                      if (context.mounted)
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                    } finally {
                      if (mounted) setState(() => _loading = false);
                    }
                  },
            isLoading: _loading,
            width: 130,
            height: 42,
          ),
        ],
      );
}
