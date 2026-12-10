import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../services/google_sign_in_helper.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../dashboard/dashboard_screen.dart';
import '../orders/order_address_picker.dart';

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
  final _businessName = TextEditingController();
  final _shopAddress = TextEditingController();
  final _taxCode = TextEditingController();
  final _auth = AuthService();
  String _role = 'customer';
  static const String _shopCategory = 'food';
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _loading = false;

  bool get _isBusiness => _role == 'business';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    _businessName.dispose();
    _shopAddress.dispose();
    _taxCode.dispose();
    super.dispose();
  }

  Future<void> _pickShopAddress() async {
    final address = await showDialog<OrderAddress>(
      context: context,
      builder: (_) => OrderAddressPicker(
        title: 'Chọn địa chỉ quán',
        initialStreet: _shopAddress.text.split(',').first.trim(),
      ),
    );
    if (!mounted || address == null) return;
    setState(() => _shopAddress.text = address.fullAddress);
  }

  Future<void> _searchShopAddress() async {
    final place = await showDialog<PlaceSuggestion>(
      context: context,
      builder: (_) => PlaceSearchDialog(
        title: 'Tìm nhanh địa chỉ quán',
        initialQuery: _shopAddress.text.trim(),
      ),
    );
    if (!mounted || place == null) return;
    setState(() => _shopAddress.text = place.fullAddress);
  }

  Future<void> _register() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final user = await _auth.register(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        phone: _phone.text,
        role: _role,
        businessName: _isBusiness ? _businessName.text : null,
        shopAddress: _isBusiness ? _shopAddress.text : null,
        taxCode: _isBusiness ? _taxCode.text : null,
        shopCategory: _isBusiness ? _shopCategory : null,
      );
      if (!mounted) return;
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
        decoration: BoxDecoration(gradient: AppGradients.background),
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
                        child: Icon(Icons.arrow_back_ios_new_rounded,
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
                            _isBusiness
                                ? 'Đăng ký tài khoản Người bán (Business) để mở quán bán đồ ăn & nước uống.'
                                : 'Nhập thông tin để tạo tài khoản.',
                            style: GoogleFonts.inter(
                                color: AppColors.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 20),

                          // ─ Loại tài khoản ─
                          _sectionHeader('LOẠI TÀI KHOẢN',
                              Icons.badge_outlined),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _roleOption(
                                  value: 'customer',
                                  title: 'Khách hàng',
                                  subtitle: 'Đặt hàng & đặt xe',
                                  icon: Icons.person_outline_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _roleOption(
                                  value: 'business',
                                  title: 'Người bán (Business)',
                                  subtitle: 'Bán đồ ăn & nước uống',
                                  icon: Icons.restaurant_outlined,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          if (_isBusiness) ...[
                            _sectionHeader('THÔNG TIN QUÁN / CỬA HÀNG',
                                Icons.restaurant_menu_rounded),
                            const SizedBox(height: 14),
                            const FieldLabel('TÊN QUÁN / CỬA HÀNG *'),
                            TextFormField(
                              controller: _businessName,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary, fontSize: 14),
                              decoration: const InputDecoration(
                                hintText: 'VD: Quán Ăn Gia Minh, Trà Sữa May...',
                                prefixIcon: Icon(Icons.store_outlined),
                              ),
                              validator: (v) {
                                if (!_isBusiness) return null;
                                final n = v?.trim() ?? '';
                                if (n.isEmpty) {
                                  return 'Vui lòng nhập tên quán / cửa hàng.';
                                }
                                if (n.length > 180) {
                                  return 'Tên quán tối đa 180 ký tự.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            const FieldLabel('LĨNH VỰC KINH DOANH'),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.accent.withValues(alpha: .4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.fastfood_rounded,
                                      color: AppColors.accent, size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Đồ ăn & Nước uống',
                                      style: GoogleFonts.inter(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            const FieldLabel('ĐỊA CHỈ QUÁN'),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _shopAddress,
                                    textInputAction: TextInputAction.next,
                                    style: GoogleFonts.inter(
                                        color: AppColors.textPrimary,
                                        fontSize: 14),
                                    decoration: InputDecoration(
                                      hintText:
                                          'Chọn khu vực hoặc bấm Tìm nhanh',
                                      prefixIcon: const Icon(
                                          Icons.location_on_outlined),
                                      suffixIcon: IconButton(
                                        tooltip: 'Chọn tỉnh/thành và phường/xã',
                                        onPressed: _loading
                                            ? null
                                            : _pickShopAddress,
                                        icon: const Icon(
                                          Icons.list_alt_outlined,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 54,
                                  child: FilledButton.icon(
                                    onPressed:
                                        _loading ? null : _searchShopAddress,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.accent,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.search_rounded,
                                        size: 18),
                                    label: Text(
                                      'Tìm',
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const FieldLabel('MÃ SỐ THUẾ (KHÔNG BẮT BUỘC)'),
                            TextFormField(
                              controller: _taxCode,
                              textInputAction: TextInputAction.next,
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary, fontSize: 14),
                              decoration: const InputDecoration(
                                hintText: 'Nhập mã số thuế nếu có',
                                prefixIcon: Icon(Icons.receipt_long_outlined),
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],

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
                                onTap: _loading
                                    ? null
                                    : () async {
                                        setState(() => _loading = true);
                                        try {
                                          final user = await signInWithGoogle(
                                              context,
                                              auth: _auth);
                                          if (!mounted || user == null) return;
                                          Navigator.of(context)
                                              .pushAndRemoveUntil(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  DashboardScreen(user: user),
                                            ),
                                            (_) => false,
                                          );
                                        } on AuthException catch (e) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(e.message)),
                                            );
                                          }
                                        } catch (_) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Đăng nhập Google thất bại. Vui lòng thử lại.',
                                                ),
                                              ),
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(() => _loading = false);
                                          }
                                        }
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

  Widget _roleOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _role == value;
    return GestureDetector(
      onTap: () => setState(() => _role = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: .14)
              : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? AppColors.accent
                : AppColors.textMuted.withValues(alpha: .22),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.accent : AppColors.textSecondary,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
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
