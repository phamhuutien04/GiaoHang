import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class DriverSearchMapDialog extends StatefulWidget {
  const DriverSearchMapDialog({
    super.key,
    required this.orderId,
    required this.latitude,
    required this.longitude,
  });

  final int orderId;
  final double latitude;
  final double longitude;

  @override
  State<DriverSearchMapDialog> createState() => _DriverSearchMapDialogState();
}

class _DriverSearchMapDialogState extends State<DriverSearchMapDialog>
    with SingleTickerProviderStateMixin {
  final _auth = AuthService();
  late final AnimationController _radar;
  Timer? _poller;
  String _status = 'searching_driver';
  String? _driverName;
  double? _distanceKm;
  int? _etaMinutes;

  bool get _found => const {
        'driver_proposed',
        'driver_assigned',
        'driver_accepted',
      }.contains(_status);
  bool get _canCancel => const {
        'pending_assignment',
        'searching_driver',
        'driver_proposed',
        'driver_assigned',
        'driver_accepted',
      }.contains(_status);

  Future<void> _cancelOrder() async {
    final reasons = const [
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
                    leading: const Icon(Icons.radio_button_unchecked_rounded,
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
    if (reason == null) return;
    try {
      await _auth.cancelCustomerOrder(widget.orderId, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã hủy đơn giao hàng.')),
      );
      Navigator.pop(context);
    } on AuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _radar = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _poller = Timer.periodic(const Duration(seconds: 3), (_) => _checkOrder());
    _checkOrder();
  }

  Future<void> _checkOrder() async {
    try {
      final data = await _auth.orders(limit: 50);
      final orders = data['orders'] as List<dynamic>? ?? [];
      final raw = orders.cast<Map<String, dynamic>>().where(
            (order) => (order['id'] as num?)?.toInt() == widget.orderId,
          );
      if (raw.isEmpty || !mounted) return;
      final order = raw.first;
      setState(() {
        _status = (order['current_status'] ?? 'searching_driver').toString();
        _driverName = order['driver_name'] as String?;
        _distanceKm = double.tryParse(
            (order['driver_distance_km'] ?? '').toString());
        _etaMinutes = int.tryParse(
            (order['driver_eta_minutes'] ?? '').toString());
      });
      if (_found) _radar.stop();
    } catch (_) {
      // Keep the search animation alive; the next poll can recover.
    }
  }

  @override
  void dispose() {
    _poller?.cancel();
    _radar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.all(18),
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24)),
                child: SizedBox(
                  height: 330,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _OpenStreetMapTiles(
                        latitude: widget.latitude,
                        longitude: widget.longitude,
                      ),
                      Container(color: const Color(0x33233B5D)),
                      Center(
                        child: AnimatedBuilder(
                          animation: _radar,
                          builder: (_, __) => Transform.rotate(
                            angle: _radar.value * math.pi * 2,
                            child: CustomPaint(
                              size: const Size.square(230),
                              painter: _RadarPainter(found: _found),
                            ),
                          ),
                        ),
                      ),
                      const Center(
                        child: Icon(Icons.person_pin_circle_rounded,
                            color: AppColors.accent, size: 38),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          color: Colors.white.withValues(alpha: .88),
                          child: const Text(
                            '© OpenStreetMap contributors',
                            style: TextStyle(color: Colors.black87, fontSize: 9),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Text(
                      _found ? 'Đã tìm thấy tài xế!' : 'Đang tìm tài xế gần bạn…',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _found
                          ? '${_driverName ?? 'Tài xế gần nhất'} · ${_distanceKm?.toStringAsFixed(1) ?? '?'} km · khoảng ${_etaMinutes ?? '?'} phút'
                          : 'ShipMatch AI đang quét các tài xế online trong bán kính 5 km quanh điểm lấy.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(_found
                            ? Icons.check_circle_outline_rounded
                            : Icons.receipt_long_outlined),
                        label: Text(_found
                            ? 'Theo dõi tài xế'
                            : 'Theo dõi trong đơn hàng'),
                      ),
                    ),
                    if (_canCancel) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: _cancelOrder,
                          icon: const Icon(Icons.cancel_outlined,
                              color: AppColors.error),
                          label: Text('Hủy đơn',
                              style:
                                  GoogleFonts.inter(color: AppColors.error)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _OpenStreetMapTiles extends StatelessWidget {
  const _OpenStreetMapTiles({required this.latitude, required this.longitude});
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    const zoom = 14;
    final n = math.pow(2, zoom).toDouble();
    final centerX = ((longitude + 180) / 360 * n).floor();
    final latRad = latitude * math.pi / 180;
    final centerY = ((1 -
                math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
            2 *
            n)
        .floor();
    return LayoutBuilder(builder: (context, constraints) {
      const tileSize = 256.0;
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (var row = -1; row <= 1; row++)
            for (var col = -1; col <= 1; col++)
              Positioned(
                left: constraints.maxWidth / 2 + col * tileSize - tileSize / 2,
                top: constraints.maxHeight / 2 + row * tileSize - tileSize / 2,
                width: tileSize,
                height: tileSize,
                child: Image.network(
                  'https://tile.openstreetmap.org/$zoom/${centerX + col}/${centerY + row}.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: const Color(0xFF173251)),
                ),
              ),
        ],
      );
    });
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.found});
  final bool found;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final color = found ? AppColors.success : AppColors.accent;
    final ring = Paint()
      ..color = color.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(center, radius * .67, ring);
    canvas.drawCircle(center, radius * .34, ring);
    final sweep = Paint()
      ..shader = SweepGradient(
        colors: [Colors.transparent, color.withValues(alpha: .65)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, sweep);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.found != found;
}
