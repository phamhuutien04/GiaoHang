import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../theme/app_theme.dart';

/// Interactive animated route visualization between Shipper (Pickup/Driver) and Receiver (Dropoff).
class DeliveryRouteCard extends StatefulWidget {
  const DeliveryRouteCard({
    super.key,
    required this.pickupTitle,
    required this.pickupAddress,
    required this.deliveryTitle,
    required this.deliveryAddress,
    required this.status,
    this.driverName,
    this.driverPlate,
    this.distanceText,
    this.etaText,
    this.pickupLatitude,
    this.pickupLongitude,
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.showMap = true,
  });

  final String pickupTitle;
  final String pickupAddress;
  final String deliveryTitle;
  final String deliveryAddress;
  final String status;
  final String? driverName;
  final String? driverPlate;
  final String? distanceText;
  final String? etaText;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final bool showMap;

  @override
  State<DeliveryRouteCard> createState() => _DeliveryRouteCardState();
}

class _DeliveryRouteCardState extends State<DeliveryRouteCard> {
  List<_GeoPoint>? _roadRoute;
  double? _roadDistanceKm;
  int? _roadEtaMinutes;
  int _routeRequestVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadRoadRoute();
  }

  @override
  void didUpdateWidget(covariant DeliveryRouteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pickupLatitude != widget.pickupLatitude ||
        oldWidget.pickupLongitude != widget.pickupLongitude ||
        oldWidget.deliveryLatitude != widget.deliveryLatitude ||
        oldWidget.deliveryLongitude != widget.deliveryLongitude) {
      _roadRoute = null;
      _roadDistanceKm = null;
      _roadEtaMinutes = null;
      _loadRoadRoute();
    }
  }

  Future<void> _loadRoadRoute() async {
    final requestVersion = ++_routeRequestVersion;
    if (!widget.showMap) return;
    final pLat = widget.pickupLatitude;
    final pLon = widget.pickupLongitude;
    final dLat = widget.deliveryLatitude;
    final dLon = widget.deliveryLongitude;
    if (pLat == null || pLon == null || dLat == null || dLon == null) return;
    try {
      final uri = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/$pLon,$pLat;$dLon,$dLat?overview=full&geometries=geojson');
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = json['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) return;
      final route = routes.first as Map<String, dynamic>;
      final geometry = route['geometry'] as Map<String, dynamic>;
      final coordinates = geometry['coordinates'] as List<dynamic>;
      if (!mounted || requestVersion != _routeRequestVersion) return;
      setState(() {
        _roadRoute = coordinates.map((raw) {
          final pair = raw as List<dynamic>;
          return _GeoPoint((pair[1] as num).toDouble(),
              (pair[0] as num).toDouble());
        }).toList(growable: false);
        _roadDistanceKm = (route['distance'] as num).toDouble() / 1000;
        _roadEtaMinutes = math.max(
            1, ((route['duration'] as num).toDouble() / 60).round());
      });
    } catch (_) {
      // The map still displays both endpoints if routing is unavailable.
    }
  }

  int get _stepIndex => switch (widget.status) {
        'pending_assignment' || 'searching_driver' => 0,
        'driver_proposed' || 'driver_assigned' || 'driver_accepted' => 1,
        'pickup_in_progress' || 'picked_up' => 2,
        'delivery_in_progress' => 3,
        'delivered' => 4,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    final step = _stepIndex;

    return Container(
      decoration: AppDeco.card(radius: 24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Animated Route Canvas ─────────────────────────────────
          if (widget.showMap) SizedBox(
            height: 210,
            child: Stack(
              children: [
                Positioned.fill(child: _buildMap()),
                // Top-left live badge
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .82),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.accent.withValues(alpha: .4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'OpenStreetMap',
                          style: GoogleFonts.inter(
                            color: AppColors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Top-right distance & ETA pill
                Positioned(
                  top: 14,
                  right: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .82),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .12)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.route_rounded,
                            color: AppColors.gold, size: 13),
                        const SizedBox(width: 5),
                        Text(
                          '${widget.distanceText ?? (_roadDistanceKm == null ? '-- km' : '${_roadDistanceKm!.toStringAsFixed(1)} km')} • ${widget.etaText ?? (_roadEtaMinutes == null ? '-- phút' : '$_roadEtaMinutes phút')}',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Bottom labels for Pickup & Dropoff pins
                Positioned(
                  left: 16,
                  bottom: 24,
                  child: _PinTag(
                    label: 'NGƯỜI GỬI',
                    color: AppColors.accent,
                    icon: Icons.storefront_rounded,
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 24,
                  child: _PinTag(
                    label: 'NGƯỜI NHẬN',
                    color: AppColors.success,
                    icon: Icons.flag_rounded,
                  ),
                ),
              ],
            ),
          ),

          // ── Step Progress Bar ─────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: _RouteStepper(activeStep: step),
          ),

          Divider(
              color: AppColors.textMuted.withValues(alpha: .18), height: 20),

          // ── Sender -> Shipper -> Receiver Details ─────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              children: [
                _EndpointRow(
                  icon: Icons.radio_button_checked_rounded,
                  iconColor: AppColors.accent,
                  badge: 'ĐIỂM LẤY HÀNG',
                  title: widget.pickupTitle,
                  subtitle: widget.pickupAddress,
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 15, top: 4, bottom: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 2,
                        height: 26,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.accent, AppColors.success],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color:
                                    AppColors.accent.withValues(alpha: .22)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.delivery_dining_rounded,
                                  color: AppColors.gold, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  const {
                                    'pending_assignment', 'searching_driver',
                                    'driver_proposed', 'driver_assigned',
                                    'driver_accepted', 'pickup_in_progress',
                                  }.contains(widget.status)
                                      ? 'Đang chờ shipper lấy hàng'
                                      : widget.driverName != null
                                      ? 'Tài xế: ${widget.driverName}${widget.driverPlate != null ? ' • ${widget.driverPlate}' : ''}'
                                      : 'Theo dõi trạng thái giao hàng ở trên',
                                  style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _EndpointRow(
                  icon: Icons.location_on_rounded,
                  iconColor: AppColors.success,
                  badge: 'ĐIỂM GIAO HÀNG',
                  title: widget.deliveryTitle,
                  subtitle: widget.deliveryAddress,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final pLat = widget.pickupLatitude;
    final pLon = widget.pickupLongitude;
    final dLat = widget.deliveryLatitude;
    final dLon = widget.deliveryLongitude;
    if (pLat == null || pLon == null || dLat == null || dLon == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Cần tọa độ điểm lấy và điểm giao để xem hành trình.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final pickup = _GeoPoint(pLat, pLon);
    final delivery = _GeoPoint(dLat, dLon);
    return _OpenStreetRoadMap(
      points: _roadRoute ?? [pickup, delivery],
      pickup: pickup,
      delivery: delivery,
      hasRoadRoute: _roadRoute != null,
    );
  }
}

class _GeoPoint {
  const _GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

typedef MapCoordinates = ({double latitude, double longitude});

class OpenStreetPointPicker extends StatefulWidget {
  const OpenStreetPointPicker({
    super.key,
    required this.title,
    required this.center,
    this.initialPoint,
  });

  final String title;
  final MapCoordinates center;
  final MapCoordinates? initialPoint;

  @override
  State<OpenStreetPointPicker> createState() => _OpenStreetPointPickerState();
}

class _OpenStreetPointPickerState extends State<OpenStreetPointPicker> {
  late MapCoordinates _center = widget.center;
  late MapCoordinates? _point = widget.initialPoint;
  late int _zoom = widget.initialPoint == null ? 13 : 16;

  MapCoordinates _fromWorld(Offset offset) {
    final scale = 256.0 * (1 << _zoom);
    final y = math.pi * (1 - 2 * (offset.dy / scale).clamp(0, 1));
    return (
      latitude: (2 * math.atan(math.exp(y)) - math.pi / 2) * 180 / math.pi,
      longitude: (offset.dx % scale) / scale * 360 - 180,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 560,
          height: 360,
          child: LayoutBuilder(builder: (context, constraints) {
            final half = Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
            final center = _world(_GeoPoint(_center.latitude, _center.longitude), _zoom);
            final origin = center - half;
            final end = center + half;
            final tileCount = 1 << _zoom;
            final point = _point;
            final marker = point == null
                ? null
                : _world(_GeoPoint(point.latitude, point.longitude), _zoom) - origin;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (event) => setState(() {
                      final current = _world(
                          _GeoPoint(_center.latitude, _center.longitude), _zoom);
                      _center = _fromWorld(current - event.delta);
                    }),
                    onTapUp: (event) => setState(() {
                      _point = _fromWorld(origin + event.localPosition);
                    }),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        const Positioned.fill(child: ColoredBox(color: Color(0xFF173251))),
                        for (var x = (origin.dx / 256).floor(); x <= (end.dx / 256).floor(); x++)
                          for (var y = math.max(0, (origin.dy / 256).floor());
                              y <= math.min(tileCount - 1, (end.dy / 256).floor()); y++)
                            Positioned(
                              left: x * 256 - origin.dx,
                              top: y * 256 - origin.dy,
                              width: 256,
                              height: 256,
                              child: Image.network(
                                'https://tile.openstreetmap.org/$_zoom/${x % tileCount}/$y.png',
                                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Text('Không tải được bản đồ'),
                                ),
                              ),
                            ),
                        if (marker != null)
                          Positioned(
                            left: marker.dx - 16,
                            top: marker.dy - 32,
                            child: const Icon(Icons.location_on, size: 32, color: Colors.redAccent),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: Material(
                    child: Column(children: [
                      IconButton(
                        tooltip: 'Phóng to',
                        onPressed: _zoom < 19 ? () => setState(() => _zoom++) : null,
                        icon: const Icon(Icons.add),
                      ),
                      IconButton(
                        tooltip: 'Thu nhỏ',
                        onPressed: _zoom > 3 ? () => setState(() => _zoom--) : null,
                        icon: const Icon(Icons.remove),
                      ),
                    ]),
                  ),
                ),
                const Positioned(
                  right: 4,
                  bottom: 4,
                  child: Material(child: Text('© OpenStreetMap contributors')),
                ),
              ],
            );
          }),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
          FilledButton(
            onPressed: _point == null ? null : () => Navigator.pop(context, _point),
            child: const Text('Dùng điểm đã ghim'),
          ),
        ],
      );
}

Offset _world(_GeoPoint point, int zoom) {
  final scale = 256.0 * (1 << zoom);
  final x = (point.longitude + 180) / 360 * scale;
  final lat = point.latitude.clamp(-85.0511, 85.0511) * math.pi / 180;
  final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * scale;
  return Offset(x, y);
}

class _OpenStreetRoadMap extends StatelessWidget {
  const _OpenStreetRoadMap({
    required this.points,
    required this.pickup,
    required this.delivery,
    required this.hasRoadRoute,
  });
  final List<_GeoPoint> points;
  final _GeoPoint pickup;
  final _GeoPoint delivery;
  final bool hasRoadRoute;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          var zoom = 1;
          for (var candidate = 17; candidate >= 1; candidate--) {
            final pixels = points.map((p) => _world(p, candidate));
            final minX = pixels.map((p) => p.dx).reduce(math.min);
            final maxX = pixels.map((p) => p.dx).reduce(math.max);
            final minY = pixels.map((p) => p.dy).reduce(math.min);
            final maxY = pixels.map((p) => p.dy).reduce(math.max);
            if (maxX - minX <= size.width - 90 &&
                maxY - minY <= size.height - 70) {
              zoom = candidate;
              break;
            }
          }
          final worlds = points.map((p) => _world(p, zoom)).toList();
          final minX = worlds.map((p) => p.dx).reduce(math.min);
          final maxX = worlds.map((p) => p.dx).reduce(math.max);
          final minY = worlds.map((p) => p.dy).reduce(math.min);
          final maxY = worlds.map((p) => p.dy).reduce(math.max);
          final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
          final leftWorld = center.dx - size.width / 2;
          final topWorld = center.dy - size.height / 2;
          final firstTileX = (leftWorld / 256).floor();
          final lastTileX = ((leftWorld + size.width) / 256).ceil() - 1;
          final tileCount = 1 << zoom;
          final firstTileY = math.max(0, (topWorld / 256).floor());
          final lastTileY = math.min(tileCount - 1, ((topWorld + size.height) / 256).ceil() - 1);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Container(color: const Color(0xFF173251)),
              for (var x = firstTileX; x <= lastTileX; x++)
                for (var y = firstTileY; y <= lastTileY; y++)
                  Positioned(
                    left: x * 256 - leftWorld,
                    top: y * 256 - topWorld,
                    width: 256,
                    height: 256,
                    child: Image.network(
                      'https://tile.openstreetmap.org/$zoom/${x % tileCount}/$y.png',
                      fit: BoxFit.cover,
                      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, __, ___) =>
                          Container(color: const Color(0xFF173251)),
                    ),
                  ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _RoadRoutePainter(
                    points: points,
                    pickup: pickup,
                    delivery: delivery,
                    zoom: zoom,
                    leftWorld: leftWorld,
                    topWorld: topWorld,
                    hasRoadRoute: hasRoadRoute,
                  ),
                ),
              ),
              Positioned(
                right: 6,
                bottom: 4,
                child: Container(
                  color: Colors.white.withValues(alpha: .88),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: const Text('© OpenStreetMap contributors',
                      style: TextStyle(color: Colors.black87, fontSize: 8)),
                ),
              ),
            ],
          );
        },
      );
}

class _RoadRoutePainter extends CustomPainter {
  const _RoadRoutePainter({
    required this.points,
    required this.pickup,
    required this.delivery,
    required this.zoom,
    required this.leftWorld,
    required this.topWorld,
    required this.hasRoadRoute,
  });
  final List<_GeoPoint> points;
  final _GeoPoint pickup;
  final _GeoPoint delivery;
  final int zoom;
  final double leftWorld;
  final double topWorld;
  final bool hasRoadRoute;

  Offset _screen(_GeoPoint point) {
    final scale = 256.0 * math.pow(2, zoom).toDouble();
    final x = (point.longitude + 180) / 360 * scale - leftWorld;
    final lat = point.latitude.clamp(-85.0511, 85.0511) * math.pi / 180;
    final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) /
            2 * scale -
        topWorld;
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = _screen(points[i]);
      if (i == 0) path.moveTo(p.dx, p.dy); else path.lineTo(p.dx, p.dy);
    }
    if (hasRoadRoute) canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    if (hasRoadRoute) canvas.drawPath(
        path,
        Paint()
          ..color = AppColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    final start = _screen(pickup);
    final end = _screen(delivery);
    canvas.drawCircle(start, 9, Paint()..color = Colors.white);
    canvas.drawCircle(start, 6, Paint()..color = AppColors.accent);
    canvas.drawCircle(end, 9, Paint()..color = Colors.white);
    canvas.drawCircle(end, 6, Paint()..color = AppColors.success);

  }

  @override
  bool shouldRepaint(covariant _RoadRoutePainter oldDelegate) => true;
}

class _PinTag extends StatelessWidget {
  const _PinTag(
      {required this.label, required this.color, required this.icon});
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: .86),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: .45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 13),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.inter(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .6,
              ),
            ),
          ],
        ),
      );
}

class _EndpointRow extends StatelessWidget {
  const _EndpointRow({
    required this.icon,
    required this.iconColor,
    required this.badge,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final Color iconColor;
  final String badge;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration:
                AppDeco.iconBox(iconColor.withValues(alpha: .15), radius: 10),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  badge,
                  style: GoogleFonts.inter(
                    color: iconColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

class _RouteStepper extends StatelessWidget {
  const _RouteStepper({required this.activeStep});
  final int activeStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['Tạo đơn', 'Nhận đơn', 'Lấy hàng', 'Đang giao', 'Hoàn tất'];
    return Row(
      children: List.generate(labels.length, (i) {
        final done = i <= activeStep;
        final current = i == activeStep;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == 0
                          ? Colors.transparent
                          : (i <= activeStep
                              ? AppColors.accent
                              : AppColors.textMuted.withValues(alpha: .25)),
                    ),
                  ),
                  Container(
                    width: current ? 14 : 10,
                    height: current ? 14 : 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done
                          ? (i == 4 ? AppColors.success : AppColors.accent)
                          : AppColors.surfaceElevated,
                      border: Border.all(
                        color: done
                            ? (i == 4 ? AppColors.success : AppColors.accent)
                            : AppColors.textMuted.withValues(alpha: .4),
                        width: 2,
                      ),
                      boxShadow: current
                          ? [
                              BoxShadow(
                                color: AppColors.accent.withValues(alpha: .6),
                                blurRadius: 8,
                              )
                            ]
                          : null,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i == labels.length - 1
                          ? Colors.transparent
                          : (i < activeStep
                              ? AppColors.accent
                              : AppColors.textMuted.withValues(alpha: .25)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: done ? AppColors.textPrimary : AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
