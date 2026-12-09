import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/delivery_route_map.dart';
import 'order_create_screen.dart';

// ─── Status Metadata ──────────────────────────────────────────────────────────
const Map<String, String> orderStatusLabels = {
  'pending_assignment': 'Chờ phân công',
  'searching_driver': 'Đang tìm tài xế',
  'driver_proposed': 'Đã đề xuất',
  'driver_assigned': 'Đã phân công',
  'driver_accepted': 'Tài xế đang đến',
  'pickup_in_progress': 'Tài xế đã đến điểm lấy',
  'picked_up': 'Đã lấy hàng',
  'delivery_in_progress': 'Đang giao hàng',
  'delivered': 'Đã giao',
  'delivery_failed': 'Giao thất bại',
  'cancelled': 'Đã hủy',
};

Color orderStatusColor(String status) => switch (status) {
      'pending_assignment' || 'searching_driver' => AppColors.warning,
      'driver_proposed' || 'driver_assigned' || 'driver_accepted' => AppColors.info,
      'pickup_in_progress' || 'picked_up' => const Color(0xFF7B2FFF),
      'delivery_in_progress' => AppColors.accent,
      'delivered' => AppColors.success,
      'delivery_failed' => AppColors.error,
      'cancelled' => AppColors.textMuted,
      _ => AppColors.info,
    };

String formatVnd(num amount) {
  final str = amount.round().toString();
  return '${str.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
}

// ─── Orders View (Embeddable in Dashboard or Standalone) ───────────────────────
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _auth = AuthService();
  List<Order> orders = [];
  bool isLoading = true;
  String? error;
  int currentPage = 1;
  int totalPages = 1;
  String? selectedStatus;

  static const List<String> statuses = [
    'pending_assignment',
    'searching_driver',
    'driver_accepted',
    'pickup_in_progress',
    'delivery_in_progress',
    'delivered',
    'cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    setState(() {
      isLoading = true;
      error = null;
    });
    try {
      final data = await _auth.orders(
        page: currentPage,
        limit: 20,
        status: selectedStatus,
      );
      if (!mounted) return;
      final rawList = (data['orders'] as List?) ?? const [];
      final pagination = data['pagination'] as Map<String, dynamic>?;
      setState(() {
        orders = rawList
            .map((x) => Order.fromJson(x as Map<String, dynamic>))
            .toList();
        totalPages = (pagination?['pages'] as num?)?.toInt() ?? 1;
        if (totalPages < 1) totalPages = 1;
        isLoading = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'Không tải được danh sách đơn hàng.';
        isLoading = false;
      });
    }
  }

  void _onStatusChanged(String? value) {
    setState(() {
      selectedStatus = value;
      currentPage = 1;
    });
    _fetchOrders();
  }

  Future<void> _openCreateOrder() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
    );
    if (created == true) {
      _fetchOrders();
    }
  }

  void _viewOrder(Order order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(orderId: order.id, initialOrder: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Header + Create CTA ──────────────────────────────
        Row(
          children: [
            Expanded(
              child: SectionTitle(
                'Đơn giao hàng',
                subtitle: 'Theo dõi trạng thái và lộ trình giao nhận trực quan.',
              ),
            ),
            const SizedBox(width: 12),
            GlowButton(
              label: 'Tạo đơn mới',
              icon: Icons.add_rounded,
              onPressed: _openCreateOrder,
              width: 148,
              height: 44,
            ),
          ],
        ),
        const SizedBox(height: 18),

        // ── Status Filter Chips ──────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterPill(
                label: 'Tất cả',
                selected: selectedStatus == null,
                color: AppColors.accent,
                onTap: () => _onStatusChanged(null),
              ),
              ...statuses.map((s) => _FilterPill(
                    label: orderStatusLabels[s] ?? s,
                    selected: selectedStatus == s,
                    color: orderStatusColor(s),
                    onTap: () => _onStatusChanged(s),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── Body ─────────────────────────────────────────────
        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 60),
            child: Center(
                child: CircularProgressIndicator(color: AppColors.accent)),
          )
        else if (error != null)
          _OrdersErrorState(message: error!, onRetry: _fetchOrders)
        else if (orders.isEmpty)
          _OrdersEmptyState(onCreate: _openCreateOrder)
        else ...[
          ...orders.map((order) => _OrderCard(
                order: order,
                onTap: () => _viewOrder(order),
              )),
          const SizedBox(height: 12),
          // Pagination
          if (totalPages > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: AppDeco.card(radius: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: currentPage > 1
                        ? () {
                            setState(() => currentPage--);
                            _fetchOrders();
                          }
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: AppColors.accent),
                  ),
                  Text(
                    'Trang $currentPage / $totalPages',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  IconButton(
                    onPressed: currentPage < totalPages
                        ? () {
                            setState(() => currentPage++);
                            _fetchOrders();
                          }
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded,
                        color: AppColors.accent),
                  ),
                ],
              ),
            ),
        ],
      ],
    );

    if (widget.embedded) return content;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: AppDeco.card(radius: 12),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textSecondary, size: 17),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Quản lý giao hàng',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: content,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? color.withValues(alpha: .18)
                  : AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected
                    ? color
                    : AppColors.textMuted.withValues(alpha: .25),
              ),
            ),
            child: Text(
              label,
              style: GoogleFonts.inter(
                color: selected ? color : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = orderStatusColor(order.currentStatus);
    final label =
        orderStatusLabels[order.currentStatus] ?? order.currentStatus;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: AppDeco.card(radius: 20),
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
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration:
                          AppDeco.iconBox(color.withValues(alpha: .15)),
                      child: Icon(Icons.local_shipping_rounded,
                          color: color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.orderNumber,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ngày tạo: ${order.createdAt.toLocal().toString().split('.')[0]}',
                            style: GoogleFonts.inter(
                                color: AppColors.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(label: label, color: color, small: true),
                  ],
                ),
                const SizedBox(height: 14),
                // Mini route preview
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.radio_button_checked,
                              color: AppColors.accent, size: 13),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.pickupAddress ?? 'Điểm lấy hàng đã chọn',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded,
                              color: AppColors.success, size: 13),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              order.deliveryAddress ?? 'Điểm giao hàng đã chọn',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (order.driverName != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.delivery_dining_rounded,
                            color: AppColors.info, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${order.driverName}${order.driverPlate == null ? '' : ' · ${order.driverPlate}'}',
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (order.driverEtaMinutes != null)
                          Text(
                            '${order.driverDistanceKm?.toStringAsFixed(1) ?? '?'} km · ${order.driverEtaMinutes} phút',
                            style: GoogleFonts.inter(
                              color: AppColors.info,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatVnd(order.totalPrice),
                      style: GoogleFonts.inter(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          'Xem lộ trình',
                          style: GoogleFonts.inter(
                            color: AppColors.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded,
                            size: 15, color: AppColors.accent),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrdersEmptyState extends StatelessWidget {
  const _OrdersEmptyState({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(32),
        decoration: AppDeco.glassCard(),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration:
                  AppDeco.iconBox(AppColors.accent.withValues(alpha: .15)),
              child: const Icon(Icons.inventory_2_outlined,
                  color: AppColors.accent, size: 30),
            ),
            const SizedBox(height: 16),
            Text(
              'Chưa có đơn giao hàng nào',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Tạo đơn đầu tiên để theo dõi lộ trình trực quan giữa người giao và người nhận.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 20),
            GlowButton(
              label: 'Tạo đơn giao hàng',
              icon: Icons.add_rounded,
              onPressed: onCreate,
              width: 210,
              height: 46,
            ),
          ],
        ),
      );
}

class _OrdersErrorState extends StatelessWidget {
  const _OrdersErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: AppDeco.card(),
        child: Column(
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 42, color: AppColors.error),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                    color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 16),
            OutlineGlowButton(
                label: 'Thử lại',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
                height: 42),
          ],
        ),
      );
}

// ─── Order Detail & Route Tracking Screen ─────────────────────────────────────
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
  });
  final int orderId;
  final Order? initialOrder;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final _auth = AuthService();
  late Order? order = widget.initialOrder;
  List<StatusTransition> transitions = [];
  List<OrderNote> notes = [];
  bool isLoading = true;
  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => isLoading = true);
    try {
      final results = await Future.wait([
        _auth.orderDetail(widget.orderId),
        _auth.orderTransitions(widget.orderId).catchError((Object _) => <dynamic>[]),
        _auth.orderNotes(widget.orderId).catchError((Object _) => <dynamic>[]),
      ]);
      if (!mounted) return;
      final detailData = results[0] as Map<String, dynamic>;
      final rawTransitions = results[1] as List<dynamic>;
      final rawNotes = results[2] as List<dynamic>;

      setState(() {
        if (detailData['order'] != null) {
          order = Order.fromJson(detailData['order'] as Map<String, dynamic>);
        }
        transitions = rawTransitions
            .map((x) => StatusTransition.fromJson(x as Map<String, dynamic>))
            .toList();
        notes = rawNotes
            .map((x) => OrderNote.fromJson(x as Map<String, dynamic>))
            .toList();
        isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = order;
    final statusColor =
        current != null ? orderStatusColor(current.currentStatus) : AppColors.info;
    final statusLabel = current != null
        ? (orderStatusLabels[current.currentStatus] ?? current.currentStatus)
        : '';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: AppDeco.card(radius: 12),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textSecondary, size: 17),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        current?.orderNumber ?? 'Chi tiết & Lộ trình',
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (current != null)
                      StatusBadge(label: statusLabel, color: statusColor),
                  ],
                ),
              ),

              Expanded(
                child: isLoading && current == null
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: AppColors.accent))
                    : current == null
                        ? Center(
                            child: Text('Không tìm thấy đơn hàng.',
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary)))
                        : RefreshIndicator(
                            color: AppColors.accent,
                            onRefresh: _loadAll,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding:
                                  const EdgeInsets.fromLTRB(20, 8, 20, 32),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 960),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // ── Route Visualization ───────────
                                    DeliveryRouteCard(
                                      pickupTitle: current.pickupName ??
                                          'Người gửi / Điểm lấy',
                                      pickupAddress: current.pickupAddress ??
                                          'Địa chỉ lấy hàng mặc định',
                                      deliveryTitle: current.deliveryName ??
                                          'Người nhận hàng',
                                      deliveryAddress:
                                          current.deliveryAddress ??
                                              'Địa chỉ giao hàng',
                                      status: current.currentStatus,
                                      driverName: current.driverName,
                                      driverPlate: current.driverPlate,
                                      showMap: false,
                                    ),
                                    const SizedBox(height: 20),

                                    // ── Order Summary ─────────────────
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: AppDeco.card(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Thông tin đơn hàng',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              )),
                                          const SizedBox(height: 14),
                                          InfoRow('Mã đơn', current.orderNumber),
                                          InfoRow('Trạng thái', statusLabel,
                                              valueColor: statusColor),
                                          InfoRow(
                                              'Ngày tạo',
                                              current.createdAt
                                                  .toLocal()
                                                  .toString()
                                                  .split('.')[0]),
                                          InfoRow('Tổng cước',
                                              formatVnd(current.totalPrice),
                                              valueColor: AppColors.accent),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // ── Timeline Transitions ──────────
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: AppDeco.card(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Lịch sử hành trình',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              )),
                                          const SizedBox(height: 14),
                                          if (transitions.isEmpty)
                                            Text(
                                              'Chưa có cập nhật trạng thái mới.',
                                              style: GoogleFonts.inter(
                                                  color: AppColors.textMuted,
                                                  fontSize: 13),
                                            )
                                          else
                                            ...transitions.map((t) =>
                                                _TransitionTile(transition: t)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    // ── Notes ─────────────────────────
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: AppDeco.card(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Ghi chú giao nhận',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              )),
                                          const SizedBox(height: 14),
                                          if (notes.isEmpty)
                                            Text('Chưa có ghi chú nào.',
                                                style: GoogleFonts.inter(
                                                    color: AppColors.textMuted,
                                                    fontSize: 13))
                                          else
                                            ...notes.map((n) => Container(
                                                  margin: const EdgeInsets.only(
                                                      bottom: 10),
                                                  padding:
                                                      const EdgeInsets.all(14),
                                                  decoration: BoxDecoration(
                                                    color: AppColors
                                                        .surfaceElevated,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                    border: const Border(
                                                      left: BorderSide(
                                                          color:
                                                              AppColors.accent,
                                                          width: 3),
                                                    ),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(n.content,
                                                          style: GoogleFonts.inter(
                                                              color: AppColors
                                                                  .textPrimary,
                                                              fontSize: 13)),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        '${n.createdByName} • ${n.createdAt.toLocal().toString().split('.')[0]}',
                                                        style: GoogleFonts.inter(
                                                            color: AppColors
                                                                .textMuted,
                                                            fontSize: 11),
                                                      ),
                                                    ],
                                                  ),
                                                )),
                                        ],
                                      ),
                                    ),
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
}

class _TransitionTile extends StatelessWidget {
  const _TransitionTile({required this.transition});
  final StatusTransition transition;

  @override
  Widget build(BuildContext context) {
    final toLabel =
        orderStatusLabels[transition.toStatus] ?? transition.toStatus;
    final fromLabel = transition.fromStatus != null
        ? (orderStatusLabels[transition.fromStatus] ?? transition.fromStatus!)
        : 'Khởi tạo';
    final color = orderStatusColor(transition.toStatus);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$fromLabel → $toLabel',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  transition.createdAt.toLocal().toString().split('.')[0],
                  style: GoogleFonts.inter(
                      color: AppColors.textMuted, fontSize: 11),
                ),
                if (transition.reason != null &&
                    transition.reason!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    transition.reason!,
                    style: GoogleFonts.inter(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Models ───────────────────────────────────────────────────────────────────
class Order {
  Order({
    required this.id,
    required this.orderNumber,
    required this.currentStatus,
    required this.totalPrice,
    required this.createdAt,
    required this.updatedAt,
    this.pickupName,
    this.pickupAddress,
    this.deliveryName,
    this.deliveryAddress,
    this.driverName,
    this.driverPlate,
    this.driverDistanceKm,
    this.driverEtaMinutes,
    this.pickupLatitude,
    this.pickupLongitude,
    this.deliveryLatitude,
    this.deliveryLongitude,
  });

  final int id;
  final String orderNumber;
  final String currentStatus;
  final double totalPrice;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? pickupName;
  final String? pickupAddress;
  final String? deliveryName;
  final String? deliveryAddress;
  final String? driverName;
  final String? driverPlate;
  final double? driverDistanceKm;
  final int? driverEtaMinutes;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? deliveryLatitude;
  final double? deliveryLongitude;

  factory Order.fromJson(Map<String, dynamic> json) => Order(
        id: (json['id'] as num).toInt(),
        orderNumber: (json['order_number'] ?? json['orderCode'] ?? '#${json['id']}')
            .toString(),
        currentStatus:
            (json['current_status'] ?? json['status'] ?? 'pending_assignment')
                .toString(),
        totalPrice: json['total_price'] is num
            ? (json['total_price'] as num).toDouble()
            : double.tryParse(
                    (json['total_price'] ?? json['totalPrice'] ?? 0)
                        .toString()) ??
                0,
        createdAt: DateTime.tryParse(
                (json['created_at'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(
                (json['updated_at'] ?? json['updatedAt'] ?? '').toString()) ??
            DateTime.now(),
        pickupName:
            (json['pickup_contact_name'] ?? json['pickupName']) as String?,
        pickupAddress:
            (json['pickup_address'] ?? json['pickupAddress']) as String?,
        deliveryName:
            (json['delivery_contact_name'] ?? json['deliveryName']) as String?,
        deliveryAddress:
            (json['delivery_address'] ?? json['deliveryAddress']) as String?,
        driverName: (json['driver_name'] ?? json['driverName']) as String?,
        driverPlate: (json['driver_plate'] ?? json['driverPlate']) as String?,
        driverDistanceKm: json['driver_distance_km'] == null
            ? null
            : double.tryParse(json['driver_distance_km'].toString()),
        driverEtaMinutes: json['driver_eta_minutes'] == null
            ? null
            : int.tryParse(json['driver_eta_minutes'].toString()),
        pickupLatitude: double.tryParse(
            (json['pickup_latitude'] ?? json['pickupLatitude'] ?? '').toString()),
        pickupLongitude: double.tryParse(
            (json['pickup_longitude'] ?? json['pickupLongitude'] ?? '').toString()),
        deliveryLatitude: double.tryParse(
            (json['delivery_latitude'] ?? json['deliveryLatitude'] ?? '').toString()),
        deliveryLongitude: double.tryParse(
            (json['delivery_longitude'] ?? json['deliveryLongitude'] ?? '').toString()),
      );
}

class StatusTransition {
  StatusTransition({
    required this.id,
    required this.fromStatus,
    required this.toStatus,
    required this.reason,
    required this.createdAt,
  });

  final int id;
  final String? fromStatus;
  final String toStatus;
  final String? reason;
  final DateTime createdAt;

  factory StatusTransition.fromJson(Map<String, dynamic> json) =>
      StatusTransition(
        id: (json['id'] as num?)?.toInt() ?? 0,
        fromStatus: (json['from_status'] ?? json['fromStatus']) as String?,
        toStatus: (json['to_status'] ?? json['toStatus'] ?? '').toString(),
        reason: json['reason'] as String?,
        createdAt: DateTime.tryParse(
                (json['created_at'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class OrderNote {
  OrderNote({
    required this.id,
    required this.content,
    required this.createdByName,
    required this.createdAt,
  });

  final int id;
  final String content;
  final String createdByName;
  final DateTime createdAt;

  factory OrderNote.fromJson(Map<String, dynamic> json) => OrderNote(
        id: (json['id'] as num?)?.toInt() ?? 0,
        content: (json['content'] ?? '').toString(),
        createdByName:
            (json['created_by_name'] ?? json['createdByName'] ?? 'Hệ thống')
                .toString(),
        createdAt: DateTime.tryParse(
                (json['created_at'] ?? json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}
