import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/delivery_route_map.dart';
import '../../widgets/proof_photo_dialog.dart';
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
  'return_in_progress': 'Đang hoàn trả hàng',
  'returned': 'Đã trả hàng',
  'cancelled': 'Đã hủy',
};

String orderStatusLabelFor(String status, {bool isRide = false}) {
  if (!isRide) return orderStatusLabels[status] ?? status;
  return switch (status) {
    'pending_assignment' => 'Chờ tìm tài xế',
    'searching_driver' => 'Đang tìm tài xế',
    'driver_proposed' || 'driver_assigned' => 'Đã tìm thấy tài xế',
    'driver_accepted' => 'Tài xế đang đến đón',
    'pickup_in_progress' => 'Tài xế đã đến điểm đón',
    'picked_up' => 'Đã lên xe',
    'delivery_in_progress' => 'Đang trên đường đến đích',
    'delivered' => 'Hoàn tất chuyến xe',
    'cancelled' => 'Đã hủy chuyến',
    _ => orderStatusLabels[status] ?? status,
  };
}

Color orderStatusColor(String status) => switch (status) {
      'pending_assignment' || 'searching_driver' => AppColors.warning,
      'driver_proposed' || 'driver_assigned' || 'driver_accepted' => AppColors.info,
      'pickup_in_progress' || 'picked_up' => const Color(0xFF7B2FFF),
      'delivery_in_progress' => AppColors.accent,
      'return_in_progress' => AppColors.warning,
      'delivered' => AppColors.success,
      'delivery_failed' || 'returned' => AppColors.error,
      'cancelled' => AppColors.textMuted,
      _ => AppColors.info,
    };

const Set<String> _customerCancellableStatuses = {
  'pending_assignment',
  'searching_driver',
  'driver_proposed',
  'driver_assigned',
  'driver_accepted',
};

Future<bool> _showCancelOrderFlow(
  BuildContext context,
  AuthService auth,
  int orderId,
) async {
  const reasons = [
    'Không còn nhu cầu giao hàng',
    'Nhập sai địa chỉ lấy hoặc giao',
    'Thời gian chờ quá lâu',
    'Muốn thay đổi loại dịch vụ',
    'Không liên hệ được người nhận',
    'Lý do khác',
  ];
  final reason = await showModalBottomSheet<String>(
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
            Text('Vì sao bạn muốn hủy đơn?',
                style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ...reasons.map((item) => ListTile(
                  leading: Icon(Icons.radio_button_unchecked_rounded,
                      color: AppColors.textSecondary),
                  title: Text(item,
                      style: GoogleFonts.inter(
                          color: AppColors.textPrimary, fontSize: 13)),
                  onTap: () => Navigator.pop(sheetContext, item),
                )),
          ],
        ),
      ),
    ),
  );
  if (reason == null || !context.mounted) return false;
  try {
    await auth.cancelCustomerOrder(orderId, reason);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã hủy đơn giao hàng.')),
      );
    }
    return true;
  } on AuthException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
    return false;
  }
}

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
    ).then((_) => _fetchOrders());
  }

  Future<void> _cancelOrder(Order order) async {
    final cancelled = await _showCancelOrderFlow(context, _auth, order.id);
    if (cancelled && mounted) {
      _fetchOrders();
    }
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
                onCancel: _customerCancellableStatuses
                        .contains(order.currentStatus)
                    ? () => _cancelOrder(order)
                    : null,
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
        decoration: BoxDecoration(gradient: AppGradients.background),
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
                        child: Icon(Icons.arrow_back_ios_new_rounded,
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
  const _OrderCard({
    required this.order,
    required this.onTap,
    this.onCancel,
  });
  final Order order;
  final VoidCallback onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final color = orderStatusColor(order.currentStatus);
    final label = orderStatusLabelFor(order.currentStatus, isRide: order.isRide);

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
                      child: Icon(
                          order.isRide
                              ? Icons.two_wheeler_rounded
                              : Icons.local_shipping_rounded,
                          color: color,
                          size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  order.orderNumber,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              if (order.isRide) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent
                                        .withValues(alpha: .16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Đặt xe',
                                    style: GoogleFonts.inter(
                                      color: AppColors.accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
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
                              order.pickupAddress ??
                                  (order.isRide
                                      ? 'Điểm đón đã chọn'
                                      : 'Điểm lấy hàng đã chọn'),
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
                              order.deliveryAddress ??
                                  (order.isRide
                                      ? 'Điểm đến đã chọn'
                                      : 'Điểm giao hàng đã chọn'),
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
                        Icon(
                            order.isRide
                                ? Icons.two_wheeler_rounded
                                : Icons.delivery_dining_rounded,
                            color: AppColors.info,
                            size: 18),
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
                        if (onCancel != null) ...[
                          TextButton.icon(
                            onPressed: onCancel,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.error,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 15),
                            label: Text(
                              'Hủy đơn',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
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
  Map<String, dynamic>? _review;
  Timer? _livePoller;
  bool isLoading = true;

  bool get _isTrackable => const {
        'pending_assignment',
        'searching_driver',
        'driver_proposed',
        'driver_assigned',
        'driver_accepted',
        'pickup_in_progress',
        'picked_up',
        'delivery_in_progress',
      }.contains(order?.currentStatus);

  @override
  void initState() {
    super.initState();
    _loadAll();
    _livePoller = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted && _isTrackable) {
        _loadAll(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _livePoller?.cancel();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) setState(() => isLoading = true);
    try {
      final results = await Future.wait([
        _auth.orderDetail(widget.orderId),
        _auth.orderTransitions(widget.orderId).catchError((Object _) => <dynamic>[]),
        _auth.orderNotes(widget.orderId).catchError((Object _) => <dynamic>[]),
      ]);
      if (!mounted) return;
      final detailData = results[0] as Map<String, dynamic>;
      final fetchedTransitions = results[1] as List<dynamic>;
      final fetchedNotes = results[2] as List<dynamic>;
      final rawTransitions = fetchedTransitions.isNotEmpty
          ? fetchedTransitions
          : ((detailData['transitions'] as List<dynamic>?) ?? const []);
      final rawNotes = fetchedNotes.isNotEmpty
          ? fetchedNotes
          : ((detailData['notes'] as List<dynamic>?) ?? const []);

      setState(() {
        if (detailData['order'] != null) {
          order = Order.fromJson(detailData['order'] as Map<String, dynamic>);
        }
        _review = detailData['review'] as Map<String, dynamic>?;
        transitions = rawTransitions
            .map((x) => StatusTransition.fromJson(x as Map<String, dynamic>))
            .toList();
        notes = rawNotes
            .map((x) => OrderNote.fromJson(x as Map<String, dynamic>))
            .toList();
        isLoading = false;
      });
    } catch (_) {
      if (mounted && !silent) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = order;
    final statusColor =
        current != null ? orderStatusColor(current.currentStatus) : AppColors.info;
    final statusLabel = current != null
        ? orderStatusLabelFor(current.currentStatus, isRide: current.isRide)
        : '';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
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
                        child: Icon(Icons.arrow_back_ios_new_rounded,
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
                                    // ── Route & Live Shipper Tracking ──
                                    DeliveryRouteCard(
                                      pickupTitle: current.pickupName ??
                                          (current.isRide
                                              ? 'Hành khách'
                                              : 'Người gửi / Điểm lấy'),
                                      pickupAddress: current.pickupAddress ??
                                          (current.isRide
                                              ? 'Điểm đón'
                                              : 'Địa chỉ lấy hàng mặc định'),
                                      deliveryTitle: current.isRide
                                          ? 'Điểm đến'
                                          : (current.deliveryName ??
                                              'Người nhận hàng'),
                                      deliveryAddress:
                                          current.deliveryAddress ??
                                              (current.isRide
                                                  ? 'Điểm đến'
                                                  : 'Địa chỉ giao hàng'),
                                      pickupPinLabel:
                                          current.isRide ? 'ĐIỂM ĐÓN' : null,
                                      deliveryPinLabel:
                                          current.isRide ? 'ĐIỂM ĐẾN' : null,
                                      status: current.currentStatus,
                                      driverName: current.driverName,
                                      driverPlate: current.driverPlate,
                                      pickupLatitude: current.pickupLatitude,
                                      pickupLongitude: current.pickupLongitude,
                                      deliveryLatitude:
                                          current.deliveryLatitude,
                                      deliveryLongitude:
                                          current.deliveryLongitude,
                                      driverLatitude: const {
                                        'driver_accepted',
                                        'pickup_in_progress',
                                        'picked_up',
                                        'delivery_in_progress',
                                      }.contains(current.currentStatus)
                                          ? current.driverLatitude
                                          : null,
                                      driverLongitude: const {
                                        'driver_accepted',
                                        'pickup_in_progress',
                                        'picked_up',
                                        'delivery_in_progress',
                                      }.contains(current.currentStatus)
                                          ? current.driverLongitude
                                          : null,
                                      showMap: current.pickupLatitude != null ||
                                          current.deliveryLatitude != null,
                                      customerOverview: true,
                                      isRide: current.isRide,
                                    ),
                                    if (const {
                                      'driver_accepted',
                                      'pickup_in_progress',
                                      'picked_up',
                                      'delivery_in_progress',
                                    }.contains(current.currentStatus)) ...[
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 14, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: AppColors.accent
                                              .withValues(alpha: .12),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: AppColors.accent
                                                .withValues(alpha: .35),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.my_location_rounded,
                                              color: AppColors.accent,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                current.driverLatitude != null
                                                    ? 'Mô phỏng vị trí tương đối của tài xế trên tuyến đường.'
                                                    : 'Đang chờ tín hiệu vị trí từ tài xế…',
                                                style: GoogleFonts.inter(
                                                  color: AppColors.textPrimary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            FilledButton.tonalIcon(
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute<void>(
                                                    builder: (_) =>
                                                        _CustomerLiveTrackScreen(
                                                      orderId: current.id,
                                                      initialOrder: current,
                                                    ),
                                                  ),
                                                ).then((_) => _loadAll(silent: true));
                                              },
                                              icon: const Icon(
                                                  Icons.fullscreen_rounded,
                                                  size: 17),
                                              label: const Text(
                                                'Xem hành trình',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 20),

                                    // ── Driver Rating (after delivered) ──
                                    if (current.currentStatus ==
                                        'delivered') ...[
                                      _DriverReviewCard(
                                        orderId: current.id,
                                        isRide: current.isRide,
                                        driverName: current.driverName,
                                        driverPlate: current.driverPlate,
                                        existingReview: _review,
                                        onSubmitted: (review) {
                                          setState(() => _review = review);
                                        },
                                      ),
                                      const SizedBox(height: 20),
                                    ],

                                    // ── Order Summary ─────────────────
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: AppDeco.card(),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                              current.isRide
                                                  ? 'Thông tin chuyến xe'
                                                  : 'Thông tin đơn hàng',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              )),
                                          const SizedBox(height: 14),
                                          InfoRow(
                                              current.isRide
                                                  ? 'Mã chuyến'
                                                  : 'Mã đơn',
                                              current.orderNumber),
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
                                          if (!current.isRide &&
                                              current.codAmount > 0)
                                            InfoRow(
                                              'Tiền thu hộ (COD)',
                                              formatVnd(current.codAmount),
                                              valueColor: AppColors.gold,
                                            ),
                                          InfoRow(
                                            'Thanh toán',
                                            current.paymentMethod == 'wallet'
                                                ? (current.paymentStatus ==
                                                        'refunded'
                                                    ? 'Ví ShipMatch (Đã hoàn tiền)'
                                                    : 'Ví ShipMatch (Đã thanh toán)')
                                                : (current.isRide
                                                    ? 'Tiền mặt'
                                                    : 'Thanh toán khi nhận hàng'),
                                            valueColor: current.paymentMethod ==
                                                    'wallet'
                                                ? AppColors.success
                                                : AppColors.textPrimary,
                                          ),
                                          if (_customerCancellableStatuses
                                              .contains(
                                                  current.currentStatus)) ...[
                                            const SizedBox(height: 14),
                                            SizedBox(
                                              width: double.infinity,
                                              child: OutlinedButton.icon(
                                                onPressed: () async {
                                                  final cancelled =
                                                      await _showCancelOrderFlow(
                                                    context,
                                                    _auth,
                                                    current.id,
                                                  );
                                                  if (cancelled && mounted) {
                                                    _loadAll();
                                                  }
                                                },
                                                style: OutlinedButton.styleFrom(
                                                  foregroundColor:
                                                      AppColors.error,
                                                  side: BorderSide(
                                                    color: AppColors.error
                                                        .withValues(alpha: .5),
                                                  ),
                                                ),
                                                icon: const Icon(
                                                    Icons.cancel_outlined,
                                                    size: 18),
                                                label: Text(
                                                  current.isRide
                                                      ? 'Hủy chuyến xe'
                                                      : 'Hủy đơn hàng',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    if (!current.isRide &&
                                        (current.pickupProofImage != null ||
                                            current.deliveryProofImage !=
                                                null)) ...[
                                      Container(
                                        padding: const EdgeInsets.all(20),
                                        decoration: AppDeco.card(),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Ảnh minh chứng giao nhận',
                                                style: GoogleFonts.inter(
                                                  color: AppColors.textPrimary,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800,
                                                )),
                                            const SizedBox(height: 12),
                                            ProofImagePreviewRow(
                                              pickupProofPath:
                                                  current.pickupProofImage,
                                              deliveryProofPath:
                                                  current.deliveryProofImage,
                                              deliveryFailed:
                                                  current.currentStatus ==
                                                          'delivery_failed' ||
                                                      current.currentStatus ==
                                                          'failed',
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                    ],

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
                                          else ...[
                                            Builder(builder: (_) {
                                              final items =
                                                  _compactTransitions(
                                                      transitions);
                                              return Column(
                                                children: List.generate(
                                                  items.length,
                                                  (i) => _TransitionTile(
                                                    transition: items[i],
                                                    isRide: current.isRide,
                                                    isLast:
                                                        i == items.length - 1,
                                                  ),
                                                ),
                                              );
                                            }),
                                          ],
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
                                          Text(
                                              current.isRide
                                                  ? 'Ghi chú chuyến xe'
                                                  : 'Ghi chú giao nhận',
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

List<StatusTransition> _compactTransitions(List<StatusTransition> raw) {
  String? bucket(String status) => switch (status) {
        'pending_assignment' || 'searching_driver' => 'search',
        'driver_accepted' => 'accepted',
        'picked_up' || 'delivery_in_progress' => 'delivering',
        'delivered' => 'delivered',
        'return_in_progress' => 'returning',
        'returned' => 'returned',
        'delivery_failed' || 'failed' => 'failed',
        'cancelled' => 'cancelled',
        _ => null,
      };
  final byBucket = <String, StatusTransition>{};
  final order = <String>[];
  for (final t in raw) {
    final key = bucket(t.toStatus);
    if (key == null) continue;
    if (!byBucket.containsKey(key)) order.add(key);
    byBucket[key] = t;
  }
  return [for (final k in order) byBucket[k]!];
}

class _TransitionTile extends StatelessWidget {
  const _TransitionTile({
    required this.transition,
    this.isRide = false,
    this.isLast = false,
  });
  final StatusTransition transition;
  final bool isRide;
  final bool isLast;

  (String, IconData, Color) _meta(String status) => switch (status) {
        'pending_assignment' || 'searching_driver' => (
            'Tìm tài xế',
            Icons.search_rounded,
            AppColors.warning,
          ),
        'driver_accepted' => (
            isRide ? 'Tài xế nhận chuyến' : 'Tài xế nhận đơn',
            isRide ? Icons.two_wheeler_rounded : Icons.delivery_dining_rounded,
            AppColors.info,
          ),
        'picked_up' || 'delivery_in_progress' => (
            isRide ? 'Đang chở khách' : 'Đang giao hàng',
            isRide ? Icons.two_wheeler_rounded : Icons.local_shipping_rounded,
            AppColors.accent,
          ),
        'delivered' => (
            isRide ? 'Hoàn tất chuyến xe' : 'Đã giao hàng',
            Icons.check_circle_rounded,
            AppColors.success,
          ),
        'delivery_failed' || 'failed' => (
            'Giao thất bại',
            Icons.error_rounded,
            AppColors.error,
          ),
        'return_in_progress' => (
            'Đang quay về trả hàng',
            Icons.assignment_return_rounded,
            AppColors.warning,
          ),
        'returned' => (
            'Đã trả hàng về người gửi',
            Icons.assignment_turned_in_rounded,
            AppColors.error,
          ),
        'cancelled' => (
            isRide ? 'Đã hủy chuyến' : 'Đã hủy đơn',
            Icons.cancel_rounded,
            AppColors.error,
          ),
        _ => (
            orderStatusLabelFor(status, isRide: isRide),
            Icons.circle_notifications_rounded,
            orderStatusColor(status),
          ),
      };

  String _shortTime(DateTime dt) {
    final l = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.hour)}:${two(l.minute)} · ${two(l.day)}/${two(l.month)}';
  }

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = _meta(transition.toStatus);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: color.withValues(alpha: .45)),
                  ),
                  child: Icon(icon, color: color, size: 15),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.textMuted.withValues(alpha: .22),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: isLast ? 2 : 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Text(
                    _shortTime(transition.createdAt),
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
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
    this.driverLatitude,
    this.driverLongitude,
    this.driverRating,
    this.pickupProofImage,
    this.deliveryProofImage,
    this.packageDescription,
    this.paymentMethod = 'cod',
    this.paymentStatus = 'unpaid',
    this.codAmount = 0,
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
  final double? driverLatitude;
  final double? driverLongitude;
  final double? driverRating;
  final String? pickupProofImage;
  final String? deliveryProofImage;
  final String? packageDescription;
  final String paymentMethod;
  final String paymentStatus;
  final double codAmount;

  bool get isRide {
    final desc = (packageDescription ?? '').trim().toLowerCase();
    final pName = (pickupName ?? '').trim().toLowerCase();
    final pAddr = (pickupAddress ?? '').trim().toLowerCase();
    return desc.startsWith('[đặt xe') ||
        desc.contains('chuyến xe di chuyển') ||
        desc.contains('chuyến đi hành khách') ||
        desc.contains('chở người') ||
        desc.startsWith('đặt xe') ||
        pName == 'hành khách' ||
        pAddr.startsWith('điểm đón gps');
  }

  factory Order.fromJson(Map<String, dynamic> json) => Order(
        id: (json['id'] as num).toInt(),
        orderNumber: (json['order_number'] ??
                json['order_code'] ??
                json['orderCode'] ??
                '#${json['id']}')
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
        driverLatitude: double.tryParse(
            (json['driver_latitude'] ?? json['driverLatitude'] ?? '').toString()),
        driverLongitude: double.tryParse(
            (json['driver_longitude'] ?? json['driverLongitude'] ?? '').toString()),
        driverRating: double.tryParse(
            (json['driver_rating'] ?? json['driverRating'] ?? '').toString()),
        pickupProofImage: (json['pickup_proof_image'] ?? json['pickupProofImage']) as String?,
        deliveryProofImage: (json['delivery_proof_image'] ?? json['deliveryProofImage']) as String?,
        packageDescription: (json['package_description'] ?? json['packageDescription']) as String?,
        paymentMethod: (json['payment_method'] ?? json['paymentMethod'] ?? 'cod').toString(),
        paymentStatus: (json['payment_status'] ?? json['paymentStatus'] ?? 'unpaid').toString(),
        codAmount: double.tryParse((json['cod_amount'] ?? json['codAmount'] ?? 0).toString()) ?? 0,
      );
}

class _CustomerLiveTrackScreen extends StatefulWidget {
  const _CustomerLiveTrackScreen({
    required this.orderId,
    required this.initialOrder,
  });

  final int orderId;
  final Order initialOrder;

  @override
  State<_CustomerLiveTrackScreen> createState() =>
      _CustomerLiveTrackScreenState();
}

class _CustomerLiveTrackScreenState extends State<_CustomerLiveTrackScreen> {
  final _auth = AuthService();
  late Order _order = widget.initialOrder;
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final data = await _auth.orderDetail(widget.orderId);
      if (!mounted) return;
      if (data['order'] != null) {
        setState(() {
          _order = Order.fromJson(data['order'] as Map<String, dynamic>);
        });
      }
    } catch (_) {
      // Keep last known position on transient network failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _order.currentStatus;
    final isRide = _order.isRide;
    final statusLabel = orderStatusLabelFor(status, isRide: isRide);
    final statusColor = orderStatusColor(status);
    final goingToPickup =
        status == 'driver_accepted' || status == 'pickup_in_progress';
    final hasDriverPos =
        _order.driverLatitude != null && _order.driverLongitude != null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: AppColors.surfaceCard,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRide ? 'Hành trình chuyến xe' : 'Hành trình giao hàng',
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _order.orderNumber,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: statusLabel,
                      color: statusColor,
                      small: true,
                    ),
                    IconButton(
                      tooltip: 'Cập nhật ngay',
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.accent),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: DeliveryRouteCard(
                pickupTitle: _order.pickupName ??
                    (isRide ? 'Điểm đón' : 'Điểm lấy hàng'),
                pickupAddress: _order.pickupAddress ?? '',
                deliveryTitle: goingToPickup
                    ? (_order.pickupName ??
                        (isRide ? 'Điểm đón' : 'Điểm lấy hàng'))
                    : (_order.deliveryName ??
                        (isRide ? 'Điểm đến' : 'Điểm giao hàng')),
                deliveryAddress: goingToPickup
                    ? (_order.pickupAddress ?? '')
                    : (_order.deliveryAddress ?? ''),
                status: status,
                driverName: _order.driverName,
                driverPlate: _order.driverPlate,
                navigationPreview: false,
                customerOverview: true,
                fillViewport: true,
                pickupPinLabel: isRide ? 'ĐIỂM ĐÓN' : 'ĐIỂM LẤY',
                deliveryPinLabel: isRide ? 'ĐIỂM ĐẾN' : 'ĐIỂM GIAO',
                pickupLatitude: _order.pickupLatitude,
                pickupLongitude: _order.pickupLongitude,
                deliveryLatitude: _order.deliveryLatitude,
                deliveryLongitude: _order.deliveryLongitude,
                driverLatitude: _order.driverLatitude,
                driverLongitude: _order.driverLongitude,
                followDriver: false,
              ),
            ),
            Material(
              color: AppColors.surfaceCard,
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: AppDeco.iconBox(
                            AppColors.accent.withValues(alpha: .15),
                            radius: 12,
                          ),
                          child: const Icon(Icons.delivery_dining_rounded,
                              color: AppColors.accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _order.driverName?.trim().isNotEmpty == true
                                    ? _order.driverName!
                                    : (isRide
                                        ? 'Tài xế đang phục vụ chuyến xe'
                                        : 'Tài xế đang giao hàng'),
                                style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                [
                                  if (_order.driverPlate != null &&
                                      _order.driverPlate!.isNotEmpty)
                                    _order.driverPlate!,
                                  if (_order.driverRating != null)
                                    '★ ${_order.driverRating!.toStringAsFixed(1)}',
                                ].join(' • '),
                                style: GoogleFonts.inter(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          label: hasDriverPos
                              ? 'Mô phỏng vị trí'
                              : 'Đang định vị',
                          color: AppColors.accent,
                          small: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      goingToPickup
                          ? (isRide
                              ? 'Tài xế đang trên đường đến đón bạn'
                              : 'Tài xế đang trên đường đến điểm lấy hàng')
                          : (isRide
                              ? 'Đang di chuyển đến điểm đến'
                              : 'Tài xế đang trên đường giao hàng'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DriverReviewCard extends StatefulWidget {
  const _DriverReviewCard({
    required this.orderId,
    this.isRide = false,
    this.driverName,
    this.driverPlate,
    this.existingReview,
    required this.onSubmitted,
  });

  final int orderId;
  final bool isRide;
  final String? driverName;
  final String? driverPlate;
  final Map<String, dynamic>? existingReview;
  final ValueChanged<Map<String, dynamic>> onSubmitted;

  @override
  State<_DriverReviewCard> createState() => _DriverReviewCardState();
}

class _DriverReviewCardState extends State<_DriverReviewCard> {
  final _auth = AuthService();
  final _commentCtrl = TextEditingController();
  int _rating = 5;
  bool _submitting = false;

  static const _deliveryQuickTags = [
    'Giao hàng nhanh',
    'Tài xế thân thiện',
    'Hàng hóa nguyên vẹn',
    'Đúng giờ',
  ];

  static const _rideQuickTags = [
    'Lái xe an toàn',
    'Tài xế thân thiện',
    'Đón đúng giờ',
    'Xe sạch sẽ',
  ];

  List<String> get _quickTags =>
      widget.isRide ? _rideQuickTags : _deliveryQuickTags;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final res = await _auth.submitOrderReview(
        orderId: widget.orderId,
        rating: _rating,
        comment: _commentCtrl.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Đã gửi đánh giá!'),
        ),
      );
      final review = res['review'] as Map<String, dynamic>? ??
          {'rating': _rating, 'comment': _commentCtrl.text.trim()};
      widget.onSubmitted(review);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existingReview;
    final driverInfo = [
      if (widget.driverName != null && widget.driverName!.trim().isNotEmpty)
        widget.driverName!.trim(),
      if (widget.driverPlate != null && widget.driverPlate!.trim().isNotEmpty)
        widget.driverPlate!.trim(),
    ].join(' • ');

    if (existing != null) {
      final stars = (existing['rating'] as num?)?.toInt() ?? 5;
      final comment = existing['comment']?.toString().trim() ?? '';
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: AppDeco.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.gold, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đánh giá tài xế của bạn',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusBadge(
                  label: '$stars/5 ★',
                  color: AppColors.success,
                  small: true,
                ),
              ],
            ),
            if (driverInfo.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Tài xế: $driverInfo',
                style: GoogleFonts.inter(
                    color: AppColors.textSecondary, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: List.generate(
                5,
                (i) => Icon(
                  i < stars ? Icons.star_rounded : Icons.star_border_rounded,
                  color: AppColors.gold,
                  size: 26,
                ),
              ),
            ),
            if (comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '"$comment"',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppDeco.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.rate_review_rounded,
                  color: AppColors.gold, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đánh giá tài xế',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (driverInfo.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              widget.isRide
                  ? 'Tài xế chuyến xe: $driverInfo'
                  : 'Tài xế giao đơn: $driverInfo',
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final star = index + 1;
              return IconButton(
                onPressed: _submitting ? null : () => setState(() => _rating = star),
                icon: Icon(
                  star <= _rating
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: AppColors.gold,
                  size: 34,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in _quickTags)
                ActionChip(
                  label: Text(tag, style: const TextStyle(fontSize: 11.5)),
                  onPressed: () {
                    final current = _commentCtrl.text.trim();
                    if (current.contains(tag)) return;
                    _commentCtrl.text =
                        current.isEmpty ? tag : '$current, $tag';
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _commentCtrl,
            maxLines: 2,
            maxLength: 500,
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              labelText: 'Nhận xét của bạn (không bắt buộc)',
              hintText: widget.isRide
                  ? 'Chia sẻ trải nghiệm chuyến đi...'
                  : 'Chia sẻ trải nghiệm giao hàng...',
              counterText: '',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send_rounded, size: 17),
            label: const Text('Gửi đánh giá tài xế'),
          ),
        ],
      ),
    );
  }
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
