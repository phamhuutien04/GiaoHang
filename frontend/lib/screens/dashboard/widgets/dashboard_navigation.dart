part of '../dashboard_screen.dart';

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
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.accent.withValues(alpha: .35),
                          blurRadius: 12,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      decoration: BoxDecoration(gradient: AppGradients.accent),
                      child: const Icon(Icons.local_shipping_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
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
              icon: isDriver ? Icons.history_rounded : Icons.local_shipping_outlined,
              label: isDriver ? 'Lịch sử & Thống kê' : 'Đơn hàng & Lộ trình',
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
            bottom:
                BorderSide(color: AppColors.textMuted.withValues(alpha: .15)),
          ),
        ),
        child: Row(children: [
          if (showMenu) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/images/app_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  decoration: BoxDecoration(gradient: AppGradients.accent),
                  child: const Icon(Icons.local_shipping_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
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
          const ThemeToggleButton(),
          const SizedBox(width: 8),
          const SupportChatButton(),
          const SizedBox(width: 8),
          const NotificationBellButton(),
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
                            style: GoogleFonts.inter(color: AppColors.error)),
                      ),
                    ],
                    child: Icon(Icons.expand_more_rounded,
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

const _shipperMapTab = 4;

const _shipperTabs = [
  (0, 'Tổng quan', Icons.space_dashboard_outlined),
  (1, 'Lịch sử', Icons.history_rounded),
  (3, 'Hồ sơ & Ví', Icons.person_outline_rounded),
];

String _shipperTabTitle(int selected) {
  if (selected == _shipperMapTab) return 'Bản đồ';
  for (final tab in _shipperTabs) {
    if (tab.$1 == selected) return tab.$2;
  }
  return 'Tổng quan';
}

const _shipperMenuWidth = 216.0;

class _ShipperTabRail extends StatelessWidget {
  const _ShipperTabRail({
    required this.selected,
    required this.extended,
    required this.onSelect,
    required this.onToggle,
    required this.onLogout,
  });

  final int selected;
  final bool extended;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;
  final VoidCallback onLogout;

  Widget _item({
    required IconData icon,
    required String label,
    required bool showLabel,
    required VoidCallback onTap,
    bool? selected,
  }) {
    final active = selected == true;
    final foreground = active ? AppColors.accent : AppColors.textSecondary;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: active ? const Color(0xFF1A3850) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: active
                ? const BorderSide(color: Color(0xFF2C5871))
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Row(children: [
                SizedBox(
                    width: 48, child: Icon(icon, color: foreground, size: 20)),
                if (showLabel)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color:
                              active ? AppColors.accent : AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        width: extended ? _shipperMenuWidth : 65,
        height: double.infinity,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeInOutCubic,
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border(
            right: BorderSide(
              color: AppThemeController.isDark
                  ? const Color(0xFF2B3D58)
                  : const Color(0xFFDCE5F2),
            ),
          ),
        ),
        clipBehavior: Clip.hardEdge,
        child: LayoutBuilder(builder: (context, size) {
          final showLabels = size.maxWidth >= 160;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  children: [
                    _item(
                      icon: extended
                          ? Icons.menu_open_rounded
                          : Icons.menu_rounded,
                      label: extended ? 'Thu gọn menu' : 'Mở rộng menu',
                      showLabel: showLabels,
                      onTap: onToggle,
                    ),
                    const Divider(height: 17, color: Color(0xFF2B3D58)),
                    for (final tab in _shipperTabs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: _item(
                          icon: tab.$3,
                          label: tab.$2,
                          showLabel: showLabels,
                          selected: selected == tab.$1,
                          onTap: () => onSelect(tab.$1),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFF2B3D58)),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: _item(
                  icon: AppThemeController.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  label: AppThemeController.isDark
                      ? 'Giao diện sáng'
                      : 'Giao diện tối',
                  showLabel: showLabels,
                  onTap: AppThemeController.toggle,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                child: _item(
                  icon: Icons.logout_rounded,
                  label: 'Đăng xuất',
                  showLabel: showLabels,
                  onTap: onLogout,
                ),
              ),
            ],
          );
        }),
      );
}

class _CompactShipperHeader extends StatelessWidget {
  const _CompactShipperHeader(
      {required this.selected,
      required this.onOpenMenu,
      required this.onLogout});

  final int selected;
  final VoidCallback onOpenMenu;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surfaceCard,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(children: [
            IconButton(
              tooltip: 'Mở menu shipper',
              onPressed: onOpenMenu,
              icon: const Icon(Icons.menu_rounded, color: AppColors.accent),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                _shipperTabTitle(selected),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            const SupportChatButton(),
            const SizedBox(width: 6),
            const NotificationBellButton(),
            const SizedBox(width: 6),
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: ThemeToggleButton(compact: true),
            ),
          ]),
        ),
      );
}
