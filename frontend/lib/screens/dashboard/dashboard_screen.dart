import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/auth_service.dart';
import '../../services/browser_location.dart';
import '../../services/route_distance.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/delivery_route_map.dart';
import '../../widgets/google_link_card.dart';
import '../../widgets/notification_bell.dart';
import '../../widgets/proof_photo_dialog.dart';
import '../../widgets/support_chat.dart';
import '../admin/admin_workspace.dart';
import '../admin/admin_vouchers_dialog.dart';
import '../auth/login_screen.dart';
import '../orders/orders_screen.dart';
import '../orders/order_create_screen.dart';
import '../orders/food_marketplace_screen.dart';
import '../wallet/wallet_screen.dart';

part 'widgets/dashboard_driver_orders.dart';
part 'widgets/dashboard_driver_map.dart';
part 'widgets/dashboard_navigation.dart';
part 'widgets/dashboard_home.dart';
part 'widgets/dashboard_business_home.dart';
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
  int? _mapTripId;
  bool _shipperMenuExpanded = true;
  late final Map<String, dynamic> _user = widget.user;
  Future<Map<String, dynamic>>? _profileFuture;
  final _auth = AuthService();
  bool get _isDriver => _user['role'] == 'driver';

  String get _name => (_user['fullName'] as String?)?.trim().isNotEmpty == true
      ? _user['fullName'] as String
      : 'Bạn';

  void _selectTab(int index) {
    setState(() {
      _selected = index;
      if (index == 3) _profileFuture = _auth.currentUser();
    });
  }

  void _openProfile() => _selectTab(3);

  void _openOrders() => _selectTab(1);

  void _openTripMap(int id) {
    setState(() {
      _mapTripId = id;
      _selected = _shipperMapTab;
    });
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.logout_rounded, color: AppColors.error),
            const SizedBox(width: 10),
            Text(
              'Đăng xuất',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Text(
          'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản không?',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 13.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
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
              onOpenMap: _openTripMap,
            ),
          1 => _isDriver
              ? _DriverOrdersView(
                  onOpenMap: _openTripMap,
                  onDelivered: () => _selectTab(0),
                )
              : const OrdersScreen(embedded: true),
          2 => const WalletScreen(),
          _shipperMapTab when _isDriver => _DriverMapView(
              key: ValueKey(_mapTripId),
              initialTripId: _mapTripId,
              onOpenOrders: _openOrders,
              onDelivered: () => _selectTab(0),
            ),
          _ => _ProfileView(
              future: _profileFuture ??= _auth.currentUser(),
              onRefresh: () =>
                  setState(() => _profileFuture = _auth.currentUser()),
              onLogout: _logout,
            ),
        };

        return Scaffold(
          drawer: _isDriver && !wide
              ? Drawer(
                  width: _shipperMenuWidth,
                  child: SafeArea(
                    child: Builder(builder: (drawerContext) {
                      void closeMenu() =>
                          Scaffold.of(drawerContext).closeDrawer();
                      return _ShipperTabRail(
                        selected: _selected,
                        extended: true,
                        onToggle: closeMenu,
                        onSelect: (index) {
                          closeMenu();
                          _selectTab(index);
                        },
                        onLogout: () {
                          closeMenu();
                          _logout();
                        },
                      );
                    }),
                  ),
                )
              : null,
          body: Container(
            decoration: BoxDecoration(gradient: AppGradients.background),
            child: SafeArea(
              child: Row(
                children: [
                  if (_isDriver && wide)
                    _ShipperTabRail(
                      selected: _selected,
                      extended: _shipperMenuExpanded,
                      onToggle: () => setState(
                          () => _shipperMenuExpanded = !_shipperMenuExpanded),
                      onSelect: _selectTab,
                      onLogout: _logout,
                    )
                  else if (wide)
                    _DesktopSidebar(
                      selected: _selected,
                      name: _name,
                      isDriver: _isDriver,
                      onSelect: _selectTab,
                      onLogout: _logout,
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        if (_isDriver && !wide)
                          Builder(
                              builder: (headerContext) => _CompactShipperHeader(
                                    selected: _selected,
                                    onOpenMenu: () =>
                                        Scaffold.of(headerContext).openDrawer(),
                                    onLogout: _logout,
                                  ))
                        else
                          _TopBar(
                            name: _name,
                            showMenu: !wide,
                            onProfile: _openProfile,
                            onLogout: _logout,
                          ),
                        Expanded(
                          child: _selected == 2 ||
                                  (_isDriver && _selected == _shipperMapTab)
                              ? page
                              : SingleChildScrollView(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 32 : 18,
                                    20,
                                    wide ? 32 : 18,
                                    32,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 1140),
                                      child: page,
                                    ),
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
          bottomNavigationBar: wide || _isDriver
              ? null
              : NavigationBar(
                  selectedIndex: _selected,
                  onDestinationSelected: _selectTab,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.space_dashboard_outlined),
                      selectedIcon: Icon(Icons.space_dashboard_rounded),
                      label: 'Tổng quan',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.local_shipping_outlined),
                      selectedIcon: Icon(Icons.local_shipping_rounded),
                      label: 'Đơn hàng',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.account_balance_wallet_outlined),
                      selectedIcon: Icon(Icons.account_balance_wallet),
                      label: 'Ví',
                    ),
                    NavigationDestination(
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
