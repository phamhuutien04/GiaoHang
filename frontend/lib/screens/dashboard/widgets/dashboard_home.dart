part of '../dashboard_screen.dart';

// ─── Home View ────────────────────────────────────────────────────────────────
class _HomeView extends StatelessWidget {
  const _HomeView({
    required this.user,
    required this.onOpenProfile,
    required this.onOpenOrders,
    required this.onOpenMap,
  });
  final Map<String, dynamic> user;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOrders;
  final ValueChanged<int> onOpenMap;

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
    if (role == 'driver') {
      return _DriverHome(name: name, onOpenMap: onOpenMap);
    }
    if (role == 'business') {
      return _BusinessHome(
        name: name,
        onOpenOrders: onOpenOrders,
        onOpenProfile: onOpenProfile,
      );
    }

    // admin / other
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
                            builder: (_) => const CreateOrderScreen(
                                initialCategory: 'ride')),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.success.withValues(alpha: .38),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            )
                          ],
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.two_wheeler_rounded,
                              color: AppColors.primary, size: 17),
                          const SizedBox(width: 8),
                          Text(
                            'Đặt xe ngay',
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
                          Icon(Icons.add_circle_outline_rounded,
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
