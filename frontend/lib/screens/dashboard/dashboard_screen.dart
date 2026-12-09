import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../services/browser_location.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../admin/admin_workspace.dart';
import '../auth/login_screen.dart';
import '../orders/orders_screen.dart';
import '../orders/order_create_screen.dart';
import '../wallet/wallet_screen.dart';

part 'widgets/dashboard_driver_orders.dart';
part 'widgets/dashboard_navigation.dart';
part 'widgets/dashboard_home.dart';
part 'widgets/dashboard_quote.dart';
part 'widgets/dashboard_driver_home.dart';
part 'widgets/dashboard_empty_card.dart';
part 'widgets/dashboard_account_actions.dart';
part 'widgets/dashboard_vehicle_form.dart';
part 'widgets/dashboard_profile.dart';
part 'widgets/dashboard_services.dart';
part 'widgets/dashboard_error_panel.dart';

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
