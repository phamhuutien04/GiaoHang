import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/browser_location.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import 'admin_workspace.dart';
import 'login_screen.dart';
import 'orders_screen.dart';
import 'order_create_screen.dart';
import 'wallet_screen.dart';

// ─── Helpers ──────────────────────────────────────────────────────────────────
String _roleName(String role) => switch (role) {
      'customer' => 'Khách hàng',
      'business' => 'Doanh nghiệp',
      'employee' => 'Nhân viên',
      'driver' => 'Tài xế',
      'admin' => 'Quản trị viên',
      _ => 'Người dùng',
    };

String _profileAddress(Map<String, dynamic> user) {
  final value = [user['addressLine'], user['ward'], user['city']]
      .whereType<String>()
      .where((p) => p.trim().isNotEmpty)
      .join(', ');
  return value.isEmpty ? 'Chưa cập nhật' : value;
}

String _feeLabel(String key) => switch (key) {
      'baseFee' => 'Giá cơ bản',
      'distanceFee' => 'Phí khoảng cách',
      'weightFee' => 'Phụ phí khối lượng',
      'serviceSurcharge' => 'Phụ phí dịch vụ',
      'bulkySurcharge' => 'Phụ phí kích thước',
      'discount' => 'Giảm giá',
      'total' => 'Tổng cộng',
      _ => key
    };

// ═══════════════════════════════════════════════════════════════════════════════
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selected = 0;
  late final Map<String, dynamic> _user = widget.user;
  Future<Map<String, dynamic>>? _profileFuture;
  final _auth = AuthService();
  bool get _isDriver => _user['role'] == 'driver';

  String get _name => (_user['fullName'] as String?)?.trim().isNotEmpty == true
      ? _user['fullName'] as String
      : 'Bạn';

  void _openProfile() {
    setState(() {
      _selected = 2;
      _profileFuture = _auth.currentUser();
    });
  }

  void _openOrders() {
    setState(() {
      _selected = 1;
    });
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_user['role'] == 'admin') {
      return AdminWorkspace(
        name: _name,
        onLogout: _logout,
        management: const _AccountActions(role: 'admin'),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;
        final page = switch (_selected) {
          0 => _HomeView(
              user: _user,
              onOpenProfile: _openProfile,
              onOpenOrders: _openOrders,
            ),
          1 => _isDriver
              ? const _DriverOrdersView()
              : const OrdersScreen(embedded: true),
          2 => const WalletScreen(),
          _ => _ProfileView(
              future: _profileFuture ??= _auth.currentUser(),
              onRefresh: () =>
                  setState(() => _profileFuture = _auth.currentUser()),
            ),
        };

        return Scaffold(
          body: Container(
            decoration:
                const BoxDecoration(gradient: AppGradients.background),
            child: SafeArea(
              child: Row(
                children: [
                  if (wide)
                    _DesktopSidebar(
                      selected: _selected,
                      name: _name,
                      isDriver: _isDriver,
                      onSelect: (value) {
                        setState(() {
                          _selected = value;
                          if (value == 2)
                            _profileFuture = _auth.currentUser();
                        });
                      },
                      onLogout: _logout,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(
                          name: _name,
                          showMenu: !wide,
                          onProfile: _openProfile,
                          onLogout: _logout,
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              wide ? 32 : 18,
                              20,
                              wide ? 32 : 18,
                              32,
                            ),
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: 1140),
                              child: page,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _selected,
                  onDestinationSelected: (value) {
                    setState(() {
                      _selected = value;
                      if (value == 3) _profileFuture = _auth.currentUser();
                    });
                  },
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.space_dashboard_outlined),
                      selectedIcon: Icon(Icons.space_dashboard_rounded),
                      label: 'Tổng quan',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.local_shipping_outlined),
                      selectedIcon: Icon(Icons.local_shipping_rounded),
                      label: _isDriver ? 'Chuyến xe' : 'Đơn hàng',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet),
                      label: 'Ví',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: 'Hồ sơ',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _DriverOrdersView extends StatefulWidget {
  const _DriverOrdersView();

  @override
  State<_DriverOrdersView> createState() => _DriverOrdersViewState();
}

class _DriverOrdersViewState extends State<_DriverOrdersView> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile;
  late Future<List<dynamic>> _offers;
  late Future<List<dynamic>> _activity;
  bool _saving = false;

  Future<String?> _selectDriverReason({required bool rejectingOffer}) async {
    final reasons = rejectingOffer
        ? const [
            'Điểm lấy quá xa',
            'Không phù hợp với lộ trình',
            'Không đủ thời gian thực hiện',
            'Phương tiện không phù hợp',
            'Lý do khác',
          ]
        : const [
            'Xe gặp sự cố',
            'Không liên hệ được khách hàng',
            'Không thể đến điểm lấy',
            'Có tình huống khẩn cấp',
            'Lý do khác',
          ];
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rejectingOffer ? 'Lý do từ chối chuyến' : 'Lý do hủy chuyến',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ...reasons.map((reason) => ListTile(
                    leading: const Icon(Icons.radio_button_unchecked_rounded,
                        color: AppColors.textSecondary),
                    title: Text(reason,
                        style: GoogleFonts.inter(
                            color: AppColors.textPrimary, fontSize: 13)),
                    onTap: () => Navigator.pop(sheetContext, reason),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() {
        _profile = _auth.driverProfile();
        _offers = _auth.driverOffers();
        _activity = _auth.driverActivity();
      });

  Future<void> _setOnline(bool online) async {
    setState(() => _saving = true);
    try {
      if (online) {
        final location = await getCurrentBrowserLocation();
        await _auth.updateDriverLocation(
          location['latitude']!,
          location['longitude']!,
          location['accuracy'] ?? 0,
        );
      }
      await _auth.setDriverAvailability(online);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, profileSnapshot) {
          final profile = profileSnapshot.data?['profile'] as Map<String, dynamic>? ??
              profileSnapshot.data;
          final online = profile?['isAvailable'] == 1 ||
              profile?['isAvailable'] == true;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Trung tâm tài xế',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                        Text('Nhận chuyến trong bán kính 5 km quanh bạn',
                            style: GoogleFonts.inter(
                                color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _setOnline(!online),
                    icon: Icon(online
                        ? Icons.gps_fixed_rounded
                        : Icons.gps_off_rounded),
                    label: Text(online ? 'Đang online' : 'Bật nhận chuyến'),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          online ? AppColors.success : AppColors.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppDeco.card(),
                child: Row(children: [
                  Icon(online ? Icons.radar_rounded : Icons.location_disabled,
                      color: online ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      online
                          ? 'GPS đang hoạt động · Hệ thống đang tìm chuyến gần nhất'
                          : 'Bạn đang offline và sẽ không nhận được đề nghị chuyến',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 22),
              Text('Đề nghị chuyến gần bạn',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _offers,
                builder: (context, snapshot) {
                  final offers = snapshot.data ?? [];
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                        child: CircularProgressIndicator(
                            color: AppColors.accent));
                  }
                  if (offers.isEmpty) {
                    return _EmptyCard(
                      icon: Icons.near_me_outlined,
                      text: online
                          ? 'Chưa có chuyến nào trong phạm vi 5 km.'
                          : 'Bật nhận chuyến để xem đơn gần bạn.',
                    );
                  }
                  return Column(
                    children: offers.map((raw) {
                      final offer = raw as Map<String, dynamic>;
                      final match = offer['matching'] as Map<String, dynamic>? ?? {};
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: AppDeco.card(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(offer['orderCode'].toString(),
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w800))),
                              Text('${offer['deliveryFee'] ?? 0} đ',
                                  style: GoogleFonts.inter(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w900)),
                            ]),
                            const SizedBox(height: 10),
                            Text('● ${offer['pickupAddress']}',
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary,
                                    fontSize: 12)),
                            const SizedBox(height: 6),
                            Text('● ${offer['deliveryAddress']}',
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 12)),
                            const SizedBox(height: 12),
                            Row(children: [
                              Expanded(
                                child: Text(
                                  '${match['distanceKm'] ?? '?'} km · ${match['etaMinutes'] ?? '?'} phút đến điểm lấy',
                                  style: GoogleFonts.inter(
                                      color: AppColors.success,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  final reason = await _selectDriverReason(
                                      rejectingOffer: true);
                                  if (reason == null) return;
                                  await _auth.rejectDriverOffer(
                                      (offer['id'] as num).toInt(), reason);
                                  _reload();
                                },
                                child: const Text('Từ chối'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () async {
                                  await _auth.acceptDriverOffer(
                                      (offer['id'] as num).toInt());
                                  _reload();
                                },
                                child: const Text('Nhận chuyến'),
                              ),
                            ]),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 22),
              Text('Chuyến của tôi',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, snapshot) {
                  final trips = snapshot.data ?? [];
                  if (trips.isEmpty) {
                    return const _EmptyCard(
                        icon: Icons.route_outlined,
                        text: 'Chưa có chuyến đang thực hiện.');
                  }
                  return Column(
                      children: trips.map((raw) {
                    final trip = raw as Map<String, dynamic>;
                    final status =
                        trip['currentStatus']?.toString() ?? 'driver_accepted';
                    final statusLabel = switch (status) {
                      'driver_accepted' => 'Đang đến điểm lấy',
                      'pickup_in_progress' => 'Đã đến điểm lấy',
                      'picked_up' => 'Đã lấy hàng',
                      'delivery_in_progress' => 'Đang giao hàng',
                      'delivered' => 'Giao hàng thành công',
                      _ => status,
                    };
                    final actionLabel = switch (status) {
                      'driver_accepted' => 'Xác nhận đã đến',
                      'pickup_in_progress' => 'Xác nhận đã lấy hàng',
                      'picked_up' => 'Bắt đầu giao',
                      'delivery_in_progress' => 'Giao thành công',
                      _ => null,
                    };
                    final fee = double.tryParse(
                            (trip['deliveryFee'] ?? 0).toString()) ??
                        0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: AppDeco.card(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.delivery_dining_rounded,
                                color: AppColors.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                  trip['orderCode']?.toString() ??
                                      'Chuyến giao',
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Text('${fee.toStringAsFixed(0)} đ',
                                style: GoogleFonts.inter(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w900)),
                          ]),
                          const SizedBox(height: 10),
                          Text(statusLabel,
                              style: GoogleFonts.inter(
                                  color: status == 'delivered'
                                      ? AppColors.success
                                      : AppColors.warning,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Text('Điểm lấy: ${trip['pickupAddress'] ?? ''}',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary,
                                  fontSize: 12)),
                          const SizedBox(height: 4),
                          Text('Điểm giao: ${trip['deliveryAddress'] ?? ''}',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary,
                                  fontSize: 12)),
                          if (status == 'delivered') ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.success.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(children: [
                                const Icon(Icons.account_balance_wallet_rounded,
                                    color: AppColors.success, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                    'Thu nhập chuyến: ${fee.toStringAsFixed(0)} đ',
                                    style: GoogleFonts.inter(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w800)),
                              ]),
                            ),
                          ],
                          if (actionLabel != null) ...[
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () async {
                                  try {
                                    final result = await _auth
                                        .advanceDriverOrder(
                                            (trip['id'] as num).toInt());
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              result['message'].toString())),
                                    );
                                    _reload();
                                  } on AuthException catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content: Text(error.message)));
                                    }
                                  }
                                },
                                icon: Icon(status == 'delivery_in_progress'
                                    ? Icons.check_circle_rounded
                                    : Icons.navigate_next_rounded),
                                label: Text(actionLabel),
                              ),
                            ),
                            if (status == 'driver_accepted' ||
                                status == 'pickup_in_progress') ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: TextButton.icon(
                                  onPressed: () async {
                                    final reason = await _selectDriverReason(
                                        rejectingOffer: false);
                                    if (reason == null) return;
                                    await _auth.cancelDriverOrder(
                                        (trip['id'] as num).toInt(), reason);
                                    _reload();
                                  },
                                  icon: const Icon(Icons.cancel_outlined,
                                      color: AppColors.error),
                                  label: Text('Hủy chuyến',
                                      style: GoogleFonts.inter(
                                          color: AppColors.error)),
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    );
                  }).toList());
                },
              ),
            ],
          );
        },
      );
}

// ─── Desktop Sidebar ──────────────────────────────────────────────────────────
class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.selected,
    required this.name,
    required this.isDriver,
    required this.onSelect,
    required this.onLogout,
  });
  final int selected;
  final String name;
  final bool isDriver;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
        width: 260,
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border(
              right: BorderSide(
                  color: AppColors.textMuted.withValues(alpha: .15))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Brand
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 28, 20, 36),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: AppGradients.accent,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.accent.withValues(alpha: .4),
                          blurRadius: 14,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: const Icon(Icons.local_shipping_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    'ShipMatch',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.3,
                    ),
                  ),
                  Text(
                    'AI PLATFORM',
                    style: GoogleFonts.inter(
                      color: AppColors.accent,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                ]),
              ]),
            ),

            // Menu label
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 18, 10),
              child: Text(
                'MENU CHÍNH',
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                ),
              ),
            ),

            _SideItem(
              icon: Icons.space_dashboard_outlined,
              label: 'Tổng quan',
              selected: selected == 0,
              onTap: () => onSelect(0),
            ),
            _SideItem(
              icon: Icons.local_shipping_outlined,
              label: isDriver ? 'Chuyến xe của tôi' : 'Đơn hàng & Lộ trình',
              selected: selected == 1,
              onTap: () => onSelect(1),
            ),
            _SideItem(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Ví của tôi',
              selected: selected == 2,
              onTap: () => onSelect(2),
            ),
            _SideItem(
              icon: Icons.person_outline_rounded,
              label: 'Hồ sơ của tôi',
              selected: selected == 3,
              onTap: () => onSelect(3),
            ),

            const Spacer(),

            // User card
            Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(14),
              decoration: AppDeco.glassCard(radius: 16),
              child: Row(children: [
                AppAvatar(name: name, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: onLogout,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: AppDeco.iconBox(
                        AppColors.error.withValues(alpha: .15),
                        radius: 10),
                    child: const Icon(Icons.logout_rounded,
                        size: 15, color: AppColors.error),
                  ),
                ),
              ]),
            ),
          ],
        ),
      );
}

class _SideItem extends StatelessWidget {
  const _SideItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Material(
          color: selected
              ? AppColors.accent.withValues(alpha: .12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.accent.withValues(alpha: .3),
                          width: 1),
                    )
                  : null,
              child: Row(children: [
                Icon(icon,
                    size: 18,
                    color: selected ? AppColors.accent : AppColors.textMuted),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    color:
                        selected ? AppColors.accent : AppColors.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

// ─── Top Bar ──────────────────────────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.name,
    required this.showMenu,
    required this.onProfile,
    required this.onLogout,
  });
  final String name;
  final bool showMenu;
  final VoidCallback onProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border(
            bottom: BorderSide(
                color: AppColors.textMuted.withValues(alpha: .15)),
          ),
        ),
        child: Row(children: [
          if (showMenu) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: AppGradients.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.local_shipping_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Text(
              'ShipMatch AI',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ] else ...[
            Text(
              'Không gian làm việc',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const Spacer(),
          // Notification dot
          Container(
            width: 36,
            height: 36,
            decoration: AppDeco.iconBox(
                AppColors.surfaceElevated,
                radius: 10),
            child: const Icon(Icons.notifications_none_rounded,
                color: AppColors.textSecondary, size: 18),
          ),
          const SizedBox(width: 10),
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onProfile,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(children: [
                AppAvatar(name: name, size: 36),
                if (!showMenu) ...[
                  const SizedBox(width: 9),
                  Text(
                    name,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (showMenu)
                  PopupMenuButton<String>(
                    color: AppColors.surfaceElevated,
                    tooltip: 'Tùy chọn',
                    onSelected: (v) =>
                        v == 'profile' ? onProfile() : onLogout(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'profile',
                        child: Text('Hồ sơ',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary)),
                      ),
                      PopupMenuItem(
                        value: 'logout',
                        child: Text('Đăng xuất',
                            style:
                                GoogleFonts.inter(color: AppColors.error)),
                      ),
                    ],
                    child: const Icon(Icons.expand_more_rounded,
                        color: AppColors.textMuted),
                  ),
              ]),
            ),
          ),
          if (!showMenu) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: onLogout,
              child: Container(
                width: 36,
                height: 36,
                decoration: AppDeco.iconBox(
                    AppColors.error.withValues(alpha: .12),
                    radius: 10),
                child: const Icon(Icons.logout_rounded,
                    size: 16, color: AppColors.error),
              ),
            ),
          ]
        ]),
      );
}

// ─── Home View ────────────────────────────────────────────────────────────────
class _HomeView extends StatelessWidget {
  const _HomeView({
    required this.user,
    required this.onOpenProfile,
    required this.onOpenOrders,
  });
  final Map<String, dynamic> user;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) {
    final fullName = (user['fullName'] as String?)?.trim() ?? '';
    final name =
        fullName.isEmpty ? 'bạn' : fullName.split(RegExp(r'\s+')).last;
    final role = user['role'] as String? ?? 'customer';

    if (role == 'customer') {
      return _CustomerHome(
        user: user,
        name: name,
        onOpenProfile: onOpenProfile,
        onOpenOrders: onOpenOrders,
      );
    }
    if (role == 'driver') return _DriverHome(name: name);

    // admin / business / other
    return _GenericHome(name: name, role: role, onOpenProfile: onOpenProfile);
  }
}

// ─── Generic Home (Admin / Business) ─────────────────────────────────────────
class _GenericHome extends StatelessWidget {
  const _GenericHome(
      {required this.name, required this.role, required this.onOpenProfile});
  final String name;
  final String role;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Greeting ────────────────────────────────
          Row(children: [
            Text('👋  ', style: GoogleFonts.inter(fontSize: 22)),
            Expanded(
              child: Text(
                'Xin chào, $name',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.3,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            'Hôm nay bạn muốn làm gì?',
            style: GoogleFonts.inter(
                color: AppColors.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 28),

          // ── Hero banner ──────────────────────────────
          _HeroBanner(onOpenProfile: onOpenProfile),
          const SizedBox(height: 24),

          // ── Account actions ──────────────────────────
          _AccountActions(role: role),
          const SizedBox(height: 28),

          // ── Features grid ────────────────────────────
          SectionTitle(
            'Trải nghiệm ShipMatch AI',
            subtitle:
                'Nền tảng quản lý giao hàng thiết kế để hành trình rõ ràng hơn.',
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 720 ? 3 : (c.maxWidth > 420 ? 2 : 1);
            const items = [
              _FeatureData(Icons.route_rounded, 'Theo dõi hành trình',
                  'Thông tin giao nhận tập trung, dễ tra cứu.'),
              _FeatureData(Icons.person_search_rounded, 'Kết nối phù hợp',
                  'Đề xuất tài xế theo nhu cầu đơn hàng.'),
              _FeatureData(Icons.dashboard_customize_rounded,
                  'Quản lý thuận tiện', 'Thông tin tài khoản tại một nơi.'),
            ];
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 155,
              ),
              itemBuilder: (_, i) => _FeatureCard(data: items[i]),
            );
          }),
          const SizedBox(height: 20),

          // ── Info card ────────────────────────────────
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppDeco.glassCard(),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Không gian tài khoản đã sẵn sàng. Các mục đơn hàng sẽ hiển thị khi nghiệp vụ giao hàng được kết nối.',
                  style: GoogleFonts.inter(
                      color: AppColors.textSecondary, height: 1.5, fontSize: 13),
                ),
              ),
            ]),
          ),
        ],
      );
}

// ─── Customer Home ────────────────────────────────────────────────────────────
class _CustomerHome extends StatelessWidget {
  const _CustomerHome({
    required this.user,
    required this.name,
    required this.onOpenProfile,
    required this.onOpenOrders,
  });
  final Map<String, dynamic> user;
  final String name;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Greeting row ─────────────────────────────
          Row(children: [
            Text('👋  ', style: GoogleFonts.inter(fontSize: 20)),
            Expanded(
              child: Text(
                'Xin chào, $name',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            StatusBadge(
              label: 'Tài khoản hoạt động',
              color: AppColors.success,
            ),
          ]),
          const SizedBox(height: 24),

          // ── Hero banner ──────────────────────────────
          _CustomerHeroBanner(
            onOpenProfile: onOpenProfile,
            onOpenOrders: onOpenOrders,
          ),
          const SizedBox(height: 26),

          // ── Service Categories (Đặt xe, Giao hàng, Đồ ăn, Đi chợ) ──
          SectionTitle(
            'Dịch vụ ShipMatch',
            subtitle: 'Chọn dịch vụ bạn cần ngay hôm nay.',
          ),
          const SizedBox(height: 14),
          const _ServiceCategoryGrid(),
          const SizedBox(height: 28),

          // ── Quick actions ────────────────────────────
          SectionTitle(
            'Không gian của bạn',
            subtitle: 'Các tiện ích được thiết kế riêng cho khách hàng.',
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) {
            final count = c.maxWidth > 700 ? 3 : 1;
            final cards = [
              _ActionCard(
                icon: Icons.add_box_outlined,
                iconColor: AppColors.success,
                title: 'Tạo đơn giao hàng',
                description: 'Nhập tuyến đường người gửi - người nhận & đặt xe ngay.',
                action: 'Tạo đơn mới',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
                ),
              ),
              _ActionCard(
                icon: Icons.route_rounded,
                iconColor: AppColors.accent,
                title: 'Đơn hàng & Lộ trình',
                description:
                    'Xem danh sách đơn hàng và lộ trình giữa người giao & nhận.',
                action: 'Xem lộ trình',
                onTap: onOpenOrders,
              ),
              _ActionCard(
                icon: Icons.calculate_outlined,
                iconColor: const Color(0xFF7B2FFF),
                title: 'Ước tính cước',
                description:
                    'Chọn dịch vụ, nhập tuyến đường và xem bảng giá.',
                action: 'Tính giá dự kiến',
                onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => const _QuoteDialog()),
              ),
            ];
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: count,
                crossAxisSpacing: 13,
                mainAxisSpacing: 13,
                mainAxisExtent: 192,
              ),
              itemBuilder: (_, i) => cards[i],
            );
          }),
          const SizedBox(height: 18),
          _AccountActions(role: user['role'] as String? ?? 'customer'),
        ],
      );
}

class _CustomerHeroBanner extends StatelessWidget {
  const _CustomerHeroBanner({
    required this.onOpenProfile,
    required this.onOpenOrders,
  });
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [Color(0xFF0C1E3D), Color(0xFF004A6C), Color(0xFF006080)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accent.withValues(alpha: .25),
              blurRadius: 40,
              offset: const Offset(0, 16),
            )
          ],
          border: Border.all(
              color: AppColors.accent.withValues(alpha: .2), width: 1),
        ),
        child: Stack(children: [
          // Decoration circles
          Positioned(
            right: -30,
            top: -30,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent.withValues(alpha: .06),
              ),
            ),
          ),
          Positioned(
            right: 20,
            bottom: -40,
            child: Icon(Icons.local_shipping_rounded,
                size: 170, color: Colors.white.withValues(alpha: .06)),
          ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: .3)),
                  ),
                  child: Text(
                    'SHIPMATCH AI · GIAO HÀNG THÔNG MINH',
                    style: GoogleFonts.inter(
                      color: AppColors.accent,
                      fontSize: 10,
                      letterSpacing: .8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Gửi hàng nhẹ nhàng,\ntheo dõi an tâm',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Quản lý thông tin nhận hàng và chuẩn bị cho hành trình giao nhận.',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: .65),
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CreateOrderScreen()),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: .4),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.add_circle_outline_rounded,
                              color: AppColors.primary, size: 17),
                          const SizedBox(width: 8),
                          Text(
                            'Tạo đơn giao hàng',
                            style: GoogleFonts.inter(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    GestureDetector(
                      onTap: onOpenOrders,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: .28)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.route_rounded,
                              color: Colors.white, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Xem lộ trình',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ]),
      );
}

// ─── Generic Hero Banner ──────────────────────────────────────────────────────
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onOpenProfile});
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 215),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            colors: [Color(0xFF0C1E3D), Color(0xFF004060)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
              color: AppColors.accent.withValues(alpha: .2), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .4),
              blurRadius: 32,
              offset: const Offset(0, 12),
            )
          ],
        ),
        child: Stack(children: [
          Positioned(
            right: -18,
            bottom: -60,
            child: Icon(Icons.local_shipping_rounded,
                size: 250, color: Colors.white.withValues(alpha: .05)),
          ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text('GIAO HÀNG THÔNG MINH • SHIPMATCH AI',
                          style: GoogleFonts.inter(
                            color: AppColors.accent,
                            fontSize: 10,
                            letterSpacing: .8,
                            fontWeight: FontWeight.w700,
                          )),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Kết nối hành trình.\nGiao nhận an tâm.',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        height: 1.2,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Quản lý giao hàng trên một nền tảng rõ ràng và tiện lợi.',
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: .6),
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    GestureDetector(
                      onTap: onOpenProfile,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          border: Border.all(
                              color: Colors.white.withValues(alpha: .3)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.person_outline_rounded,
                                  color: Colors.white, size: 15),
                              const SizedBox(width: 7),
                              Text('Xem hồ sơ',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  )),
                            ]),
                      ),
                    ),
                  ],
                ),
              ),
              if (MediaQuery.sizeOf(context).width > 700) ...[
                const SizedBox(width: 18),
                Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: .08),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: .2)),
                  ),
                  child: const Icon(Icons.local_shipping_rounded,
                      color: AppColors.accent, size: 72),
                ),
              ]
            ]),
          ),
        ]),
      );
}

// ─── Action Card ──────────────────────────────────────────────────────────────
class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        decoration: AppDeco.card(),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration:
                        AppDeco.iconBox(iconColor.withValues(alpha: .15)),
                    child: Icon(icon, color: iconColor, size: 20),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      description,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        height: 1.4,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Text(
                      action,
                      style: GoogleFonts.inter(
                        color: iconColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, color: iconColor, size: 14),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
}

// ─── Feature Data & Card ──────────────────────────────────────────────────────
class _FeatureData {
  const _FeatureData(this.icon, this.title, this.description);
  final IconData icon;
  final String title;
  final String description;
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.data});
  final _FeatureData data;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: AppDeco.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration:
                  AppDeco.iconBox(AppColors.accent.withValues(alpha: .12)),
              child: Icon(data.icon, color: AppColors.accent, size: 20),
            ),
            const SizedBox(height: 14),
            Text(
              data.title,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 5),
            Expanded(
              child: Text(
                data.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  height: 1.4,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
}

// ─── Quote Dialog ─────────────────────────────────────────────────────────────
class _QuoteDialog extends StatefulWidget {
  const _QuoteDialog();
  @override
  State<_QuoteDialog> createState() => _QuoteDialogState();
}

class _QuoteDialogState extends State<_QuoteDialog> {
  final _auth = AuthService();
  final _city = TextEditingController();
  final _weight = TextEditingController(text: '1');
  final _description = TextEditingController();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _discount = TextEditingController();
  List<dynamic> _services = [];
  List<dynamic> _addresses = [];
  int? _serviceId;
  int? _pickupAddressId;
  int? _deliveryAddressId;
  Map<String, dynamic>? _quote;
  bool _loadingServices = false;
  bool _loadingAddresses = false;
  bool _quoting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  @override
  void dispose() {
    for (final c in [
      _city, _weight, _description, _length, _width, _height, _discount
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    setState(() { _loadingAddresses = true; _error = null; });
    try {
      final addresses = await _auth.addresses();
      if (!mounted) return;
      setState(() {
        _addresses = addresses;
        _pickupAddressId = addresses.isEmpty ? null : (addresses.first['id'] as num).toInt();
        _deliveryAddressId = addresses.isEmpty ? null : (addresses.first['id'] as num).toInt();
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingAddresses = false);
    }
  }

  Future<void> _loadServices() async {
    final weight = double.tryParse(_weight.text.trim());
    if (_city.text.trim().isEmpty || weight == null || weight <= 0) {
      setState(() => _error = 'Nhập tỉnh/thành và khối lượng hợp lệ trước.');
      return;
    }
    setState(() { _loadingServices = true; _error = null; _quote = null; });
    try {
      final services = await _auth.deliveryServices(_city.text, weight);
      if (!mounted) return;
      setState(() {
        _services = services;
        _serviceId = services.isEmpty ? null : (services.first['id'] as num).toInt();
        if (services.isEmpty)
          _error = 'Chưa có dịch vụ phù hợp tại khu vực này.';
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingServices = false);
    }
  }

  Future<void> _calculate() async {
    if (_serviceId == null) { setState(() => _error = 'Hãy tìm và chọn dịch vụ trước.'); return; }
    if (_pickupAddressId == null || _deliveryAddressId == null) { setState(() => _error = 'Chọn địa chỉ lấy và giao hàng.'); return; }
    final weight = double.tryParse(_weight.text.trim());
    if (weight == null || _description.text.trim().length < 2) {
      setState(() => _error = 'Nhập mô tả hàng hóa và khối lượng hợp lệ.'); return;
    }
    final dims = [_length.text.trim(), _width.text.trim(), _height.text.trim()];
    if (dims.any((e) => e.isNotEmpty) && dims.any((e) => e.isEmpty)) {
      setState(() => _error = 'Nếu nhập kích thước, cần nhập đủ dài, rộng và cao.'); return;
    }
    setState(() { _quoting = true; _error = null; });
    try {
      final quote = await _auth.quoteDelivery({
        'serviceId': _serviceId,
        'city': _city.text.trim(),
        'pickupAddressId': _pickupAddressId,
        'deliveryAddressId': _deliveryAddressId,
        'package': {
          'description': _description.text.trim(),
          'weightKg': weight,
          if (dims.every((e) => e.isNotEmpty)) 'lengthCm': double.tryParse(dims[0]),
          if (dims.every((e) => e.isNotEmpty)) 'widthCm': double.tryParse(dims[1]),
          if (dims.every((e) => e.isNotEmpty)) 'heightCm': double.tryParse(dims[2]),
        },
        if (_discount.text.trim().isNotEmpty) 'discountCode': _discount.text.trim(),
      });
      if (mounted) setState(() => _quote = quote);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Widget _field(TextEditingController c, String label, {bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
          decoration: InputDecoration(labelText: label, isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Ước tính giá giao hàng',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 540,
          height: 580,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Khu vực & hàng hóa',
                  style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
              const SizedBox(height: 10),
              _field(_city, 'Tỉnh/thành lấy hàng'),
              _field(_description, 'Mô tả / loại hàng'),
              _field(_weight, 'Khối lượng (kg)', number: true),
              Row(children: [
                Expanded(child: _field(_length, 'Dài (cm)', number: true)),
                const SizedBox(width: 8),
                Expanded(child: _field(_width, 'Rộng (cm)', number: true)),
                const SizedBox(width: 8),
                Expanded(child: _field(_height, 'Cao (cm)', number: true)),
              ]),
              _field(_discount, 'Mã giảm giá (nếu có)'),
              GlowButton(
                label: _loadingServices ? 'Đang tìm dịch vụ...' : 'Tìm dịch vụ phù hợp',
                icon: Icons.search_rounded,
                onPressed: _loadingServices ? null : _loadServices,
                isLoading: _loadingServices,
                height: 46,
              ),
              if (_services.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _serviceId,
                  dropdownColor: AppColors.surfaceElevated,
                  style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Chọn dịch vụ', isDense: true),
                  items: _services.map((raw) {
                    final s = raw as Map<String, dynamic>;
                    return DropdownMenuItem<int>(
                      value: (s['id'] as num).toInt(),
                      child: Text('${s['serviceType']} · ${s['baseFee']} đ · ${s['estimatedHours']} giờ'),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _serviceId = v),
                ),
                const SizedBox(height: 14),
                Text('Địa chỉ giao nhận',
                    style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
                const SizedBox(height: 8),
                if (_loadingAddresses)
                  const Center(child: CircularProgressIndicator(color: AppColors.accent))
                else if (_addresses.isEmpty)
                  Text('Chưa có địa chỉ. Thêm địa chỉ trong hồ sơ.',
                      style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 12))
                else ...[
                  DropdownButtonFormField<int>(
                    value: _pickupAddressId,
                    dropdownColor: AppColors.surfaceElevated,
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Lấy hàng', isDense: true),
                    items: _addresses.map((raw) {
                      final addr = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(
                        value: (addr['id'] as num).toInt(),
                        child: Text(addr['address_line'] as String? ?? 'Địa chỉ'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _pickupAddressId = v),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    value: _deliveryAddressId,
                    dropdownColor: AppColors.surfaceElevated,
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Giao hàng', isDense: true),
                    items: _addresses.map((raw) {
                      final addr = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(
                        value: (addr['id'] as num).toInt(),
                        child: Text(addr['address_line'] as String? ?? 'Địa chỉ'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _deliveryAddressId = v),
                  ),
                  const SizedBox(height: 10),
                  GlowButton(
                    label: _quoting ? 'Đang tính...' : 'Tính giá dự kiến',
                    icon: Icons.calculate_outlined,
                    onPressed: _quoting ? null : _calculate,
                    isLoading: _quoting,
                    height: 46,
                  ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_error!, style: GoogleFonts.inter(color: AppColors.error, fontSize: 12)),
                ),
              ],
              if (_quote != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppDeco.glassCard(),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${_quote!['quotedAmount']} đ',
                      style: GoogleFonts.inter(
                        color: AppColors.accent,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Mã báo giá ${_quote!['quoteId']} · hết hạn sau 15 phút',
                      style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    Divider(color: AppColors.textMuted.withValues(alpha: .2)),
                    ...(_quote!['breakdown'] as Map<String, dynamic>).entries.map((e) =>
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Expanded(child: Text(_feeLabel(e.key),
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12))),
                          Text('${e.value} đ',
                              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 12)),
                        ]),
                      )),
                    if ((_quote!['notice'] as String? ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(_quote!['notice'] as String,
                          style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11)),
                    ],
                  ]),
                ),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Đóng', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
        ],
      );
}

// ─── Driver Home ──────────────────────────────────────────────────────────────
class _DriverHome extends StatefulWidget {
  const _DriverHome({required this.name});
  final String name;
  @override
  State<_DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<_DriverHome> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile = _auth.driverProfile();
  late Future<List<dynamic>> _vehicles = _auth.driverVehicles();
  late Future<List<dynamic>> _activity = _auth.driverActivity();
  late Future<List<dynamic>> _offers = _auth.driverOffers();
  bool _savingAvailability = false;
  bool _locating = false;
  String? _currentLocation;

  Future<void> _updateCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final location = await getCurrentBrowserLocation();
      final latitude = location['latitude']!;
      final longitude = location['longitude']!;
      await _auth.updateDriverLocation(
        latitude,
        longitude,
        location['accuracy'] ?? 0,
      );
      if (!mounted) return;
      setState(() => _currentLocation =
          '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}');
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Không lấy được vị trí. Hãy cho phép quyền Vị trí trên Chrome.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _reload() => setState(() {
        _profile = _auth.driverProfile();
        _vehicles = _auth.driverVehicles();
        _activity = _auth.driverActivity();
        _offers = _auth.driverOffers();
      });

  Future<void> _toggleAvailability(bool current) async {
    setState(() => _savingAvailability = true);
    try {
      if (!current) {
        await _updateCurrentLocation();
      }
      await _auth.setDriverAvailability(!current);
      _reload();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(!current ? 'Đã bật trạng thái sẵn sàng.' : 'Đã tạm dừng nhận đơn.')));
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _savingAvailability = false);
    }
  }

  Future<void> _editPersonal() async {
    try {
      final user = await _auth.currentUser();
      if (!mounted) return;
      final saved = await showDialog<bool>(
          context: context, builder: (_) => _EditProfileDialog(user: user));
      if (saved == true) _reload();
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final approved = profile?['approvalStatus'] == 'approved';
          final available = profile?['isAvailable'] == 1 || profile?['isAvailable'] == true;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'Xin chào, ${widget.name} 👋',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                StatusBadge(
                  label: snapshot.hasError
                      ? 'Chưa tải được'
                      : approved
                          ? available ? 'Đang sẵn sàng' : 'Đang tạm nghỉ'
                          : 'Chờ duyệt',
                  color: approved && available ? AppColors.success : AppColors.warning,
                ),
              ]),
              const SizedBox(height: 20),

              // ── Driver hero banner ───────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: AppGradients.driverHero,
                  border: Border.all(
                      color: AppColors.textMuted.withValues(alpha: .2)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: .4),
                        blurRadius: 32,
                        offset: const Offset(0, 12))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BẢNG ĐIỀU KHIỂN TÀI XẾ',
                        style: GoogleFonts.inter(
                          color: AppColors.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        )),
                    const SizedBox(height: 12),
                    Text(
                      approved
                          ? available
                              ? 'Bạn đang sẵn sàng\ncho chuyến giao mới.'
                              : 'Chủ động bật trạng thái\nkhi bạn sẵn sàng chạy đơn.'
                          : 'Hoàn tất hồ sơ để\nbắt đầu hành trình.',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      approved
                          ? 'Theo dõi phương tiện và hoạt động giao hàng tại đây.'
                          : 'Hồ sơ tài xế cần được quản trị viên duyệt trước khi nhận đơn.',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary, height: 1.5, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent,
                      )
                    else if (snapshot.hasError)
                      OutlineGlowButton(
                          label: 'Tải lại hồ sơ',
                          icon: Icons.refresh_rounded,
                          onPressed: _reload,
                          height: 44)
                    else
                      GlowButton(
                        label: _savingAvailability
                            ? '...'
                            : available ? 'Tạm dừng nhận đơn' : 'Bật sẵn sàng',
                        icon: available
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        onPressed: _savingAvailability
                            ? null
                            : () => _toggleAvailability(available),
                        isLoading: _savingAvailability,
                        height: 46,
                        gradient: available
                            ? const LinearGradient(
                                colors: [
                                  AppColors.error,
                                  Color(0xFFCC2200)
                                ])
                            : null,
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: _locating ? null : _updateCurrentLocation,
                      icon: Icon(
                          _locating
                              ? Icons.sync_rounded
                              : Icons.my_location_rounded,
                          size: 16,
                          color: AppColors.success),
                      label: Text(
                          _locating
                              ? 'Đang lấy vị trí…'
                              : 'Cập nhật vị trí hiện tại',
                          style: GoogleFonts.inter(
                              color: AppColors.success, fontSize: 13)),
                    ),
                    TextButton.icon(
                      onPressed: _editPersonal,
                      icon: const Icon(Icons.edit_outlined,
                          size: 15, color: AppColors.accent),
                      label: Text('Thông tin cá nhân',
                          style: GoogleFonts.inter(
                              color: AppColors.accent, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              if (_currentLocation != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: AppDeco.card(radius: 14),
                  child: Row(children: [
                    const Icon(Icons.location_on_rounded,
                        color: AppColors.success, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('GPS hiện tại: $_currentLocation',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 12)),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 18),

              // ── Metrics ──────────────────────────────
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  final vehicles = s.data ?? [];
                  final approved = vehicles
                      .where((v) =>
                          (v as Map<String, dynamic>)['reviewStatus'] ==
                          'approved')
                      .length;
                  return Row(children: [
                    Expanded(
                      child: MetricCard(
                        icon: Icons.directions_car_outlined,
                        label: 'Phương tiện',
                        value: '$approved/${vehicles.length}',
                        hint: 'đã được duyệt',
                        accentColor: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        icon: Icons.star_outline_rounded,
                        label: 'Đánh giá',
                        value: profile?['rating']?.toString() ?? '--',
                        hint: 'điểm tài xế',
                        accentColor: AppColors.gold,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricCard(
                        icon: Icons.task_alt_rounded,
                        label: 'Hoàn tất',
                        value: profile?['completedOrders']?.toString() ?? '0',
                        hint: 'chuyến giao',
                        accentColor: AppColors.success,
                      ),
                    ),
                  ]);
                },
              ),
              const SizedBox(height: 22),

              // ── Vehicles ─────────────────────────────
              Row(children: [
                Expanded(
                  child: Text('Phương tiện của tôi',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      )),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _DriverVehicleForm(onSaved: _reload).show(context),
                  icon: const Icon(Icons.add, color: AppColors.accent, size: 16),
                  label: Text('Thêm xe',
                      style: GoogleFonts.inter(color: AppColors.accent)),
                ),
              ]),
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting)
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  if (s.hasError)
                    return Text('Không tải được danh sách phương tiện.',
                        style: GoogleFonts.inter(color: AppColors.textMuted));
                  final vehicles = s.data ?? [];
                  if (vehicles.isEmpty)
                    return _EmptyCard(
                        icon: Icons.directions_car_outlined,
                        text: 'Chưa đăng ký phương tiện.');
                  return Column(
                    children: vehicles.map((raw) {
                      final v = raw as Map<String, dynamic>;
                      final status = v['reviewStatus'] as String? ?? 'pending';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: AppDeco.card(),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.iconBox(
                                AppColors.accent.withValues(alpha: .12)),
                            child: const Icon(Icons.two_wheeler,
                                color: AppColors.accent, size: 20),
                          ),
                          title: Text(v['plateNumber'] as String? ?? 'Xe',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              )),
                          subtitle: Text(v['vehicleType'] as String? ?? '',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusBadge(
                                label: status == 'approved'
                                    ? 'Đã duyệt'
                                    : status == 'rejected'
                                        ? 'Từ chối'
                                        : 'Chờ duyệt',
                                color: status == 'approved'
                                    ? AppColors.success
                                    : status == 'rejected'
                                        ? AppColors.error
                                        : AppColors.warning,
                                small: true,
                              ),
                              PopupMenuButton<String>(
                                color: AppColors.surfaceElevated,
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _DriverVehicleForm(onSaved: _reload)
                                        .show(context, vehicle: v);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Chỉnh sửa',
                                        style: GoogleFonts.inter(
                                            color: AppColors.textPrimary)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 20),

              Text('Đơn gần bạn (trong 5 km)',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _offers,
                builder: (context, s) {
                  final offers = s.data ?? [];
                  if (s.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator(color: AppColors.accent);
                  }
                  if (offers.isEmpty) {
                    return _EmptyCard(
                        icon: Icons.near_me_outlined,
                        text: available
                            ? 'Đang tìm đơn trong bán kính 5 km.'
                            : 'Bật sẵn sàng để nhận đơn gần bạn.');
                  }
                  return Column(children: offers.map((raw) {
                    final offer = raw as Map<String, dynamic>;
                    final matching = offer['matching'] as Map<String, dynamic>? ?? {};
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: AppDeco.card(),
                      child: ListTile(
                        title: Text(offer['orderCode']?.toString() ?? 'Đơn giao',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${matching['distanceKm'] ?? '?'} km · khoảng ${matching['etaMinutes'] ?? '?'} phút đến điểm lấy',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                        trailing: FilledButton(
                          onPressed: () async {
                            await _auth.acceptDriverOffer(
                                (offer['id'] as num).toInt());
                            _reload();
                          },
                          child: const Text('Nhận đơn'),
                        ),
                      ),
                    );
                  }).toList());
                },
              ),
              const SizedBox(height: 20),

              // ── Recent activity ───────────────────────
              Text('Hoạt động gần đây',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting)
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  if (s.hasError)
                    return _EmptyCard(
                        icon: Icons.history, text: 'Không tải được lịch sử.');
                  final orders = s.data ?? [];
                  if (orders.isEmpty)
                    return _EmptyCard(
                        icon: Icons.route_outlined,
                        text: 'Chuyến giao hoàn tất sẽ hiển thị tại đây.');
                  return Column(
                    children: orders.take(5).map((raw) {
                      final o = raw as Map<String, dynamic>;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: AppDeco.card(),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: AppDeco.iconBox(
                                AppColors.accent.withValues(alpha: .12)),
                            child: const Icon(Icons.local_shipping_outlined,
                                color: AppColors.accent, size: 18),
                          ),
                          title: Text(o['orderCode'] as String? ?? 'Đơn giao',
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(o['status'] as String? ?? '',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12)),
                          trailing: Text(
                            '${o['deliveryFee'] ?? 0} đ',
                            style: GoogleFonts.inter(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      );
}

// ─── Empty Card ───────────────────────────────────────────────────────────────
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: AppDeco.card(),
        child: Row(children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text,
                  style:
                      GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13))),
        ]),
      );
}

// ─── Account Actions ──────────────────────────────────────────────────────────
class _AccountActions extends StatefulWidget {
  const _AccountActions({required this.role});
  final String role;
  @override
  State<_AccountActions> createState() => _AccountActionsState();
}

class _AccountActionsState extends State<_AccountActions> {
  final _auth = AuthService();
  bool _busy = false;

  Future<void> _form(String title, List<String> labels,
      Future<void> Function(List<String>) submit) async {
    final controllers =
        List.generate(labels.length, (_) => TextEditingController());
    final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: Text(title,
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                      labels.length,
                      (i) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: TextField(
                              controller: controllers[i],
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary, fontSize: 13),
                              decoration: InputDecoration(labelText: labels[i]),
                            ),
                          ))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: Text('Hủy',
                        style: GoogleFonts.inter(
                            color: AppColors.textSecondary))),
                GlowButton(
                  label: 'Gửi',
                  onPressed: () async {
                    if (controllers.any((c) => c.text.trim().isEmpty)) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Vui lòng nhập đủ thông tin.')));
                      return;
                    }
                    try {
                      await submit(controllers.map((c) => c.text.trim()).toList());
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } on AuthException catch (e) {
                      if (dialogContext.mounted)
                        ScaffoldMessenger.of(dialogContext)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  },
                  width: 90,
                  height: 40,
                ),
              ],
            ));
    for (final c in controllers) { c.dispose(); }
    if (result == true && mounted)
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu.')));
  }

  Future<void> _reviewQueue() async {
    setState(() => _busy = true);
    try {
      final applications = await _auth.pendingDriverApplications();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
                title: Text('Hồ sơ tài xế chờ duyệt',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 520,
                    child: applications.isEmpty
                        ? Text('Không có hồ sơ tài xế chờ duyệt.')
                        : ListView(
                            shrinkWrap: true,
                            children: applications
                                .where((e) => e['status'] == 'pending')
                                .map((raw) {
                              final row = raw as Map<String, dynamic>;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ListTile(
                                  title: Text(row['fullName'] as String? ?? 'Tài xế',
                                      style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                                  subtitle: Text('${row['email']} · ${row['vehiclePlate']}',
                                      style: GoogleFonts.inter(fontSize: 12)),
                                  trailing: Wrap(spacing: 4, children: [
                                    IconButton(
                                        tooltip: 'Duyệt',
                                        icon: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                                        onPressed: () async {
                                          await _auth.reviewDriverApplication(row['id'] as int, 'approved', '');
                                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                                        }),
                                    IconButton(
                                        tooltip: 'Từ chối',
                                        icon: const Icon(Icons.cancel, color: AppColors.error),
                                        onPressed: () async {
                                          await _auth.reviewDriverApplication(row['id'] as int, 'rejected', 'Không đạt yêu cầu duyệt.');
                                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                                        }),
                                  ]),
                                ),
                              );
                            }).toList())),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askReason(String title) => showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
            title: Text(title, style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            content: TextField(
                controller: controller,
                maxLength: 500,
                maxLines: 3,
                style: GoogleFonts.inter(fontSize: 13),
                decoration: const InputDecoration(labelText: 'Lý do')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Hủy')),
              GlowButton(
                label: 'Xác nhận',
                onPressed: () {
                  if (controller.text.trim().length < 3) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Lý do cần ít nhất 3 ký tự.')));
                    return;
                  }
                  Navigator.pop(ctx, controller.text.trim());
                },
                width: 110,
                height: 40,
              ),
            ]);
      });

  Future<void> _manageAccounts() async {
    try {
      final users = await _auth.adminUsers();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: Text('Quản lý tài khoản',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 550,
                    height: 470,
                    child: ListView(
                        children: users.map((raw) {
                      final user = raw as Map<String, dynamic>;
                      final active = user['status'] == 'active';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                        child: ListTile(
                          title: Text(user['fullName'] as String? ?? '',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                          subtitle: Text('${user['email']} · ${user['role']}',
                              style: GoogleFonts.inter(fontSize: 12)),
                          trailing: Switch(
                              value: active,
                              activeThumbColor: Theme.of(ctx).colorScheme.primary,
                              onChanged: (value) async {
                                final reason = await _askReason(value ? 'Lý do kích hoạt' : 'Lý do tạm khóa');
                                if (reason == null || !ctx.mounted) return;
                                try {
                                  await _auth.setAccountStatus((user['id'] as num).toInt(), value ? 'active' : 'disabled', reason);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                } on AuthException catch (e) {
                                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                                }
                              }),
                        ),
                      );
                    }).toList())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _manageVehicles() async {
    try {
      final vehicles = await _auth.adminVehicles();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: Text('Duyệt phương tiện', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 550,
                    height: 460,
                    child: vehicles.isEmpty
                        ? Center(child: Text('Chưa có phương tiện.'))
                        : ListView(children: vehicles.map((raw) {
                            final v = raw as Map<String, dynamic>;
                            final pending = v['reviewStatus'] == 'pending';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              child: ListTile(
                                title: Text('${v['plateNumber']} · ${v['vehicleType']}',
                                    style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                                subtitle: Text('${v['driverName']} · ${v['reviewStatus']}',
                                    style: GoogleFonts.inter(fontSize: 12)),
                                trailing: pending
                                    ? Wrap(spacing: 4, children: [
                                        IconButton(
                                            tooltip: 'Duyệt',
                                            icon: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                                            onPressed: () async {
                                              await _auth.reviewVehicle((v['id'] as num).toInt(), 'approved', '');
                                              if (ctx.mounted) Navigator.pop(ctx);
                                            }),
                                        IconButton(
                                            tooltip: 'Từ chối',
                                            icon: const Icon(Icons.cancel, color: AppColors.error),
                                            onPressed: () async {
                                              final reason = await _askReason('Lý do từ chối');
                                              if (reason == null) return;
                                              await _auth.reviewVehicle((v['id'] as num).toInt(), 'rejected', reason);
                                              if (ctx.mounted) Navigator.pop(ctx);
                                            }),
                                      ])
                                    : Icon(Icons.verified_outlined, color: Theme.of(context).colorScheme.primary),
                              ),
                            );
                          }).toList())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = <_QuickActionItem>[];

    if (widget.role == 'customer') {
      actions.addAll([
        _QuickActionItem(
          icon: Icons.delivery_dining,
          color: AppColors.accent,
          label: 'Đăng ký tài xế',
          onTap: () => _form('Đăng ký tài xế',
              ['Số giấy phép lái xe', 'Loại xe (motorbike/car/van/truck/other)', 'Biển số xe'],
              (v) async { await _auth.applyAsDriver({'licenseNumber': v[0], 'vehicleType': v[1], 'vehiclePlate': v[2]}); }),
        ),
        _QuickActionItem(
          icon: Icons.business_outlined,
          color: const Color(0xFF7B2FFF),
          label: 'Đăng ký doanh nghiệp',
          onTap: () => _form('Đăng ký doanh nghiệp', ['Tên doanh nghiệp', 'Mã số thuế', 'Số điện thoại'],
              (v) async { await _auth.registerBusiness({'businessName': v[0], 'taxCode': v[1], 'phone': v[2]}); }),
        ),
      ]);
    } else if (widget.role == 'admin') {
      final scheme = Theme.of(context).colorScheme;
      final sections = [
        (Icons.fact_check_outlined, 'Hồ sơ tài xế', 'Xem hồ sơ đăng ký, duyệt hoặc ghi lý do từ chối.', _reviewQueue),
        (Icons.directions_car_outlined, 'Phương tiện', 'Kiểm tra thông tin xe và trạng thái xét duyệt.', _manageVehicles),
        (Icons.manage_accounts_outlined, 'Tài khoản', 'Kiểm tra tài khoản, khóa hoặc khôi phục quyền truy cập.', _manageAccounts),
      ];
      return LayoutBuilder(builder: (context, constraints) {
        const gap = 14.0;
        final columns = constraints.maxWidth >= 760 ? 3 : (constraints.maxWidth >= 490 ? 2 : 1);
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final section in sections)
            SizedBox(width: width, child: Card(
              margin: EdgeInsets.zero,
              color: scheme.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Icon(section.$1, color: scheme.primary, size: 22),
                  ),
                  const SizedBox(height: 15),
                  Text(section.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Text(section.$3, style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4)),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : section.$4,
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text('Mở danh sách'),
                  ),
                ]),
              ),
            )),
        ]);
      });
    }

    if (actions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Thao tác nhanh'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: actions
              .map((item) => GestureDetector(
                    onTap: _busy ? null : item.onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: item.color.withValues(alpha: .3)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(item.icon, color: item.color, size: 16),
                        const SizedBox(width: 8),
                        Text(item.label,
                            style: GoogleFonts.inter(
                              color: item.color,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            )),
                      ]),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _QuickActionItem {
  const _QuickActionItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
}

// ─── Driver Vehicle Form ──────────────────────────────────────────────────────
class _DriverVehicleForm {
  _DriverVehicleForm({required this.onSaved});
  final VoidCallback onSaved;

  Future<void> show(BuildContext context, {Map<String, dynamic>? vehicle}) async {
    final type = TextEditingController(text: vehicle?['vehicleType'] as String? ?? 'motorbike');
    final plate = TextEditingController(text: vehicle?['plateNumber'] as String? ?? '');
    final brand = TextEditingController(text: vehicle?['brand'] as String? ?? '');
    final model = TextEditingController(text: vehicle?['model'] as String? ?? '');
    final year = TextEditingController(text: vehicle?['year']?.toString() ?? '');
    final registration = TextEditingController(text: vehicle?['registrationNumber'] as String? ?? '');
    final weight = TextEditingController(text: vehicle?['maxWeightKg']?.toString() ?? '');

    final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(vehicle == null ? 'Đăng ký phương tiện' : 'Cập nhật phương tiện',
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          value: type.text,
                          dropdownColor: AppColors.surfaceElevated,
                          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                          decoration: const InputDecoration(labelText: 'Loại xe'),
                          items: const [
                            DropdownMenuItem(value: 'motorbike', child: Text('Xe máy')),
                            DropdownMenuItem(value: 'car', child: Text('Ô tô')),
                            DropdownMenuItem(value: 'van', child: Text('Xe van')),
                            DropdownMenuItem(value: 'truck', child: Text('Xe tải')),
                            DropdownMenuItem(value: 'other', child: Text('Khác')),
                          ],
                          onChanged: (v) { if (v != null) type.text = v; }),
                      ...[plate, brand, model, year, registration, weight].asMap().entries.map((e) =>
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextField(
                            controller: e.value,
                            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                            keyboardType: (e.key >= 3) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                            decoration: InputDecoration(
                              labelText: ['Biển số xe', 'Hãng xe', 'Dòng xe', 'Năm sản xuất', 'Số đăng ký xe', 'Tải trọng tối đa (kg)'][e.key],
                            ),
                          ),
                        )),
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
                  GlowButton(
                    label: vehicle == null ? 'Gửi duyệt' : 'Lưu & gửi duyệt',
                    onPressed: () async {
                      if (plate.text.trim().isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Nhập biển số xe.')));
                        return;
                      }
                      try {
                        final payload = {
                          'vehicleType': type.text,
                          'plateNumber': plate.text.trim(),
                          'brand': brand.text.trim(),
                          'model': model.text.trim(),
                          'year': year.text.trim().isEmpty ? null : int.tryParse(year.text.trim()),
                          'registrationNumber': registration.text.trim(),
                          'maxWeightKg': weight.text.trim().isEmpty ? null : double.tryParse(weight.text.trim()),
                        };
                        if (vehicle == null) {
                          await AuthService().registerVehicle(payload);
                        } else {
                          await AuthService().updateVehicle((vehicle['id'] as num).toInt(), payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on AuthException catch (e) {
                        if (ctx.mounted)
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
                    width: 140,
                    height: 42,
                  ),
                ]));

    type.dispose(); plate.dispose(); brand.dispose(); model.dispose();
    year.dispose(); registration.dispose(); weight.dispose();
    if (result == true) onSaved();
  }
}

// ─── Profile View ─────────────────────────────────────────────────────────────
class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.future, required this.onRefresh});
  final Future<Map<String, dynamic>> future;
  final VoidCallback onRefresh;

  Future<void> _editProfile(BuildContext context, Map<String, dynamic> user) async {
    final updated = await showDialog<bool>(context: context, builder: (_) => _EditProfileDialog(user: user));
    if (updated == true) onRefresh();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hồ sơ cá nhân',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 6),
          Text('Thông tin tài khoản ShipMatch AI của bạn.',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14)),
          const SizedBox(height: 24),
          FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(60),
                  child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return _ErrorPanel(
                    message: 'Không thể tải hồ sơ. Kiểm tra kết nối rồi thử lại.',
                    onRetry: onRefresh);
              }
              final user = snapshot.data!;
              final name = user['fullName'] as String? ?? 'Người dùng';
              final email = user['email'] as String? ?? '';
              final role = user['role'] as String? ?? 'customer';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Edit button ───────────────────────
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () => _editProfile(context, user),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.accent.withValues(alpha: .3)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.edit_outlined, color: AppColors.accent, size: 15),
                          const SizedBox(width: 7),
                          Text('Chỉnh sửa hồ sơ',
                              style: GoogleFonts.inter(color: AppColors.accent, fontSize: 13, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Identity card ─────────────────────
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: AppDeco.card(),
                    child: Row(children: [
                      AppAvatar(name: name, size: 72),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name,
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              )),
                          const SizedBox(height: 4),
                          Text(email,
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
                          const SizedBox(height: 10),
                          Row(children: [
                            StatusBadge(label: _roleName(role), color: AppColors.accent),
                            const SizedBox(width: 8),
                            StatusBadge(label: 'Đang hoạt động', color: AppColors.success),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // ── Info card ─────────────────────────
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: AppDeco.card(),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Thông tin tài khoản',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          )),
                      const SizedBox(height: 18),
                      _ProfileInfoRow(icon: Icons.badge_outlined, label: 'Họ và tên', value: name),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.alternate_email_rounded, label: 'Email đăng nhập', value: email),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.manage_accounts_outlined, label: 'Loại tài khoản', value: _roleName(role)),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.phone_outlined, label: 'Số điện thoại', value: user['phone'] as String? ?? 'Chưa cập nhật'),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.home_outlined, label: 'Địa chỉ', value: _profileAddress(user)),
                      if ((user['note'] as String? ?? '').trim().isNotEmpty) ...[
                        _divider(),
                        _ProfileInfoRow(icon: Icons.sticky_note_2_outlined, label: 'Ghi chú', value: user['note'] as String),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // ── Address book ──────────────────────
                  _AddressBookPanel(),
                  const SizedBox(height: 16),

                  // ── Privacy note ──────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: AppDeco.glassCard(),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.lock_outline_rounded, color: AppColors.accent, size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Bạn có thể sửa thông tin liên hệ và địa chỉ. Email và vai trò tài khoản được hệ thống quản lý.',
                          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12, height: 1.5),
                        ),
                      ),
                    ]),
                  ),
                ],
              );
            },
          ),
        ],
      );

  Widget _divider() => Divider(color: AppColors.textMuted.withValues(alpha: .15), height: 24);
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: AppDeco.iconBox(AppColors.accent.withValues(alpha: .1), radius: 8),
          child: Icon(icon, color: AppColors.accent, size: 15),
        ),
        const SizedBox(width: 12),
        Expanded(
            child: Text(label, style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13))),
        const SizedBox(width: 12),
        Flexible(
            child: Text(
          value,
          textAlign: TextAlign.end,
          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
        )),
      ]);
}

// ─── Address Book Panel ───────────────────────────────────────────────────────
class _AddressBookPanel extends StatefulWidget {
  @override
  State<_AddressBookPanel> createState() => _AddressBookPanelState();
}

class _AddressBookPanelState extends State<_AddressBookPanel> {
  final _auth = AuthService();
  late Future<List<dynamic>> _addresses = _auth.addresses();

  void _reload() => setState(() => _addresses = _auth.addresses());

  Future<void> _edit({Map<String, dynamic>? address}) async {
    final result = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _AddressEditor(address: address));
    if (result == null) return;
    try {
      if (address == null) {
        await _auth.addAddress(result);
      } else {
        await _auth.updateAddress((address['id'] as num).toInt(), result);
      }
      if (mounted) _reload();
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(Map<String, dynamic> address) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('Xóa địa chỉ?', style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                content: Text('Xóa địa chỉ "${address['label']}"?', style: GoogleFonts.inter(color: AppColors.textSecondary)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
                  GlowButton(label: 'Xóa', onPressed: () => Navigator.pop(ctx, true), width: 80, height: 38, gradient: const LinearGradient(colors: [AppColors.error, Color(0xFFCC2200)])),
                ]));
    if (yes != true) return;
    try {
      await _auth.deleteAddress((address['id'] as num).toInt());
      if (mounted) _reload();
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: AppDeco.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text('Địa chỉ thường dùng',
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700))),
            GestureDetector(
              onTap: () => _edit(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.accent.withValues(alpha: .3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.add_location_alt_outlined, color: AppColors.accent, size: 14),
                  const SizedBox(width: 6),
                  Text('Thêm địa chỉ', style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          FutureBuilder<List<dynamic>>(
              future: _addresses,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return LinearProgressIndicator(backgroundColor: AppColors.textMuted.withValues(alpha: .2), color: AppColors.accent);
                }
                if (snapshot.hasError) {
                  return Text('Không tải được danh sách địa chỉ.', style: GoogleFonts.inter(color: AppColors.textMuted));
                }
                final values = snapshot.data ?? [];
                if (values.isEmpty) {
                  return Text('Chưa lưu địa chỉ nào.', style: GoogleFonts.inter(color: AppColors.textMuted));
                }
                return Column(
                    children: values.map((raw) {
                  final row = raw as Map<String, dynamic>;
                  final isDefault = row['isDefault'] == true || row['isDefault'] == 1;
                  return Container(
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: isDefault
                                ? AppColors.accent.withValues(alpha: .3)
                                : AppColors.textMuted.withValues(alpha: .15)),
                      ),
                      child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: AppDeco.iconBox(
                                isDefault
                                    ? AppColors.accent.withValues(alpha: .15)
                                    : AppColors.textMuted.withValues(alpha: .1),
                                radius: 10),
                            child: Icon(isDefault ? Icons.home_rounded : Icons.location_on_outlined,
                                color: isDefault ? AppColors.accent : AppColors.textMuted, size: 18),
                          ),
                          title: Text(
                              '${row['label']}${isDefault ? ' · Mặc định' : ''}',
                              style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13)),
                          subtitle: Text(
                              '${row['contactName']} · ${row['contactPhone']}\n${row['addressLine']}, ${row['ward'] ?? ''}, ${row['city']}',
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 11)),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                              color: AppColors.surfaceElevated,
                              onSelected: (choice) async {
                                if (choice == 'edit') {
                                  await _edit(address: row);
                                } else if (choice == 'delete') {
                                  await _delete(row);
                                } else {
                                  try {
                                    await _auth.setDefaultAddress((row['id'] as num).toInt());
                                    if (mounted) _reload();
                                  } on AuthException catch (e) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                                  }
                                }
                              },
                              itemBuilder: (_) => [
                                    if (!isDefault)
                                      PopupMenuItem(
                                          value: 'default',
                                          child: Text('Đặt làm mặc định', style: GoogleFonts.inter(color: AppColors.textPrimary))),
                                    PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa', style: GoogleFonts.inter(color: AppColors.textPrimary))),
                                    PopupMenuItem(value: 'delete', child: Text('Xóa', style: GoogleFonts.inter(color: AppColors.error))),
                                  ])));
                }).toList());
              }),
        ]));
}

// ─── Address Editor ───────────────────────────────────────────────────────────
class _AddressEditor extends StatefulWidget {
  const _AddressEditor({this.address});
  final Map<String, dynamic>? address;
  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  late final fields = <String, TextEditingController>{
    'label': TextEditingController(text: widget.address?['label'] as String? ?? 'Nhà'),
    'contactName': TextEditingController(text: widget.address?['contactName'] as String? ?? ''),
    'contactPhone': TextEditingController(text: widget.address?['contactPhone'] as String? ?? ''),
    'addressLine': TextEditingController(text: widget.address?['addressLine'] as String? ?? ''),
    'ward': TextEditingController(text: widget.address?['ward'] as String? ?? ''),
    'district': TextEditingController(text: widget.address?['district'] as String? ?? ''),
    'city': TextEditingController(text: widget.address?['city'] as String? ?? ''),
    'note': TextEditingController(text: widget.address?['note'] as String? ?? ''),
  };
  bool isDefault = false;

  @override
  void initState() {
    super.initState();
    isDefault = widget.address?['isDefault'] == true || widget.address?['isDefault'] == 1;
  }

  @override
  void dispose() {
    for (final f in fields.values) { f.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.address == null ? 'Thêm địa chỉ' : 'Sửa địa chỉ',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ...fields.entries.map((entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: entry.value,
                      maxLength: entry.key == 'note' ? 500 : null,
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                          labelText: switch (entry.key) {
                        'label' => 'Tên gợi nhớ',
                        'contactName' => 'Người nhận',
                        'contactPhone' => 'Số điện thoại',
                        'addressLine' => 'Địa chỉ chi tiết',
                        'ward' => 'Phường/xã',
                        'district' => 'Quận/huyện',
                        'city' => 'Tỉnh/thành phố',
                        _ => 'Ghi chú',
                      }),
                    ),
                  )),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isDefault,
                  title: Text('Đặt làm địa chỉ mặc định',
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13)),
                  activeColor: AppColors.accent,
                  onChanged: (v) => setState(() => isDefault = v)),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
          GlowButton(
            label: 'Lưu địa chỉ',
            onPressed: () {
              if (fields.entries
                  .where((e) => !['district', 'note'].contains(e.key))
                  .any((e) => e.value.text.trim().isEmpty)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập đủ thông tin địa chỉ.')));
                return;
              }
              final result = <String, dynamic>{
                for (final e in fields.entries) e.key: e.value.text.trim(),
                'isDefault': isDefault,
              };
              Navigator.pop(context, result);
            },
            width: 130,
            height: 42,
          ),
        ],
      );
}

// ─── Edit Profile Dialog ──────────────────────────────────────────────────────
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.user});
  final Map<String, dynamic> user;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user['fullName'] as String? ?? '');
  late final _phone = TextEditingController(text: widget.user['phone'] as String? ?? '');
  late final _address = TextEditingController(text: widget.user['addressLine'] as String? ?? '');
  late final _ward = TextEditingController(text: widget.user['ward'] as String? ?? '');
  late final _city = TextEditingController(text: widget.user['city'] as String? ?? '');
  late final _note = TextEditingController(text: widget.user['note'] as String? ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose(); _phone.dispose(); _address.dispose();
    _ward.dispose(); _city.dispose(); _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AuthService().updateProfile(
        fullName: _name.text,
        phone: _phone.text,
        addressLine: _address.text,
        ward: _ward.text,
        city: _city.text,
        note: _note.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.message), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Chỉnh sửa hồ sơ',
              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Cập nhật thông tin liên hệ và địa chỉ.',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
        ]),
        content: SizedBox(
          width: 500,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .58),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...[
                      (_name, 'Họ và tên', Icons.person_outline_rounded, (String? v) => v == null || v.trim().isEmpty ? 'Nhập họ tên.' : null),
                      (_phone, 'Số điện thoại', Icons.phone_outlined, (String? v) => v == null || !RegExp(r'^[+0-9() .-]{8,24}$').hasMatch(v.trim()) ? 'Số điện thoại chưa hợp lệ.' : null),
                      (_address, 'Địa chỉ chi tiết', Icons.home_outlined, (String? v) => v == null || v.trim().isEmpty ? 'Nhập địa chỉ.' : null),
                      (_ward, 'Phường/xã', Icons.location_on_outlined, null),
                      (_city, 'Tỉnh/thành phố', Icons.map_outlined, (String? v) => v == null || v.trim().isEmpty ? 'Nhập tỉnh/thành phố.' : null),
                    ].map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TextFormField(
                          controller: t.$1,
                          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                              labelText: t.$2, prefixIcon: Icon(t.$3)),
                          validator: t.$4,
                        ))),
                    TextFormField(
                      controller: _note,
                      maxLength: 500,
                      maxLines: 3,
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú địa chỉ (không bắt buộc)',
                        prefixIcon: Icon(Icons.sticky_note_2_outlined),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          GlowButton(
            label: 'Lưu thay đổi',
            icon: Icons.check_rounded,
            onPressed: _saving ? null : _save,
            isLoading: _saving,
            width: 150,
            height: 44,
          ),
        ],
      );
}

// ─── Service Category Grid (Đặt xe, Giao hàng, Đồ ăn, Đi chợ) ────────────────
class _ServiceCategoryGrid extends StatelessWidget {
  const _ServiceCategoryGrid();

  @override
  Widget build(BuildContext context) {
    final services = [
      (
        id: 'ride',
        title: 'Đặt xe',
        subtitle: 'Xe máy • Ô tô 4-7 chỗ',
        badge: 'Nhanh 3p',
        icon: Icons.directions_car_filled_rounded,
        gradient: const [Color(0xFF00D4FF), Color(0xFF0077FF)],
        glowColor: AppColors.accent,
      ),
      (
        id: 'delivery',
        title: 'Giao hàng',
        subtitle: 'Siêu tốc & Tiết kiệm',
        badge: 'Phổ biến',
        icon: Icons.local_shipping_rounded,
        gradient: const [Color(0xFF7B2FFF), Color(0xFFB347FF)],
        glowColor: const Color(0xFF7B2FFF),
      ),
      (
        id: 'food',
        title: 'Đồ ăn',
        subtitle: 'Nóng hổi tận cửa',
        badge: 'Ưu đãi',
        icon: Icons.fastfood_rounded,
        gradient: const [Color(0xFFFFB800), Color(0xFFFF6B00)],
        glowColor: AppColors.gold,
      ),
      (
        id: 'mart',
        title: 'Đi chợ',
        subtitle: 'Thực phẩm tươi mỗi ngày',
        badge: 'Mới',
        icon: Icons.shopping_bag_rounded,
        gradient: const [Color(0xFF00E087), Color(0xFF00A86B)],
        glowColor: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 700 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: services.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 152,
          ),
          itemBuilder: (context, index) {
            final item = services[index];
            return Container(
              decoration: BoxDecoration(
                gradient: AppGradients.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: item.glowColor.withValues(alpha: .32),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: item.glowColor.withValues(alpha: .12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          CreateOrderScreen(initialCategory: item.id),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: item.gradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: item.glowColor.withValues(alpha: .4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Icon(item.icon,
                                  color: Colors.white, size: 24),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: item.glowColor.withValues(alpha: .15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: item.glowColor.withValues(alpha: .35),
                                ),
                              ),
                              child: Text(
                                item.badge,
                                style: GoogleFonts.inter(
                                  color: item.glowColor,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          item.title,
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.subtitle,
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
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ─── Error Panel ──────────────────────────────────────────────────────────────
class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: AppDeco.card(),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: GoogleFonts.inter(color: AppColors.textSecondary))),
          TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.accent, size: 16),
              label: Text('Thử lại', style: GoogleFonts.inter(color: AppColors.accent))),
        ]),
      );
}
