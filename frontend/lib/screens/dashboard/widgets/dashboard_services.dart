part of '../dashboard_screen.dart';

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
