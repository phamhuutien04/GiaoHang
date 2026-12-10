import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../services/auth_service.dart';
import '../services/route_distance.dart';
import '../theme/app_theme.dart';
import 'vector_map_fallback_stub.dart'
    if (dart.library.html) 'vector_map_fallback_web.dart';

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
    this.originLatitude,
    this.originLongitude,
    this.pickupLatitude,
    this.pickupLongitude,
    this.deliveryLatitude,
    this.deliveryLongitude,
    this.driverLatitude,
    this.driverLongitude,
    this.followDriver = false,
    this.showGeofence500m = false,
    this.geofenceSatisfied = false,
    this.pickupPinLabel,
    this.deliveryPinLabel,
    this.onRouteLoaded,
    this.showMap = true,
    this.navigationPreview = false,
    this.fillViewport = false,
    this.customerOverview = false,
    this.isRide = false,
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
  final double? originLatitude;
  final double? originLongitude;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? deliveryLatitude;
  final double? deliveryLongitude;
  final double? driverLatitude;
  final double? driverLongitude;
  final bool followDriver;
  final bool showGeofence500m;
  final bool geofenceSatisfied;
  final String? pickupPinLabel;
  final String? deliveryPinLabel;
  final ValueChanged<List<MapCoordinates>>? onRouteLoaded;
  final bool showMap;
  final bool navigationPreview;
  final bool fillViewport;
  final bool customerOverview;
  final bool isRide;

  @override
  State<DeliveryRouteCard> createState() => _DeliveryRouteCardState();
}

class _DeliveryRouteCardState extends State<DeliveryRouteCard> {
  List<_GeoPoint>? _roadRoute;
  List<_NavStep> _navSteps = const [];
  bool _routeUnavailable = false;
  bool _loadingRoute = false;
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
    if (oldWidget.showMap != widget.showMap ||
        oldWidget.originLatitude != widget.originLatitude ||
        oldWidget.originLongitude != widget.originLongitude ||
        oldWidget.pickupLatitude != widget.pickupLatitude ||
        oldWidget.pickupLongitude != widget.pickupLongitude ||
        oldWidget.deliveryLatitude != widget.deliveryLatitude ||
        oldWidget.deliveryLongitude != widget.deliveryLongitude) {
      _roadRoute = null;
      _navSteps = const [];
      _routeUnavailable = false;
      _loadingRoute = false;
      _roadDistanceKm = null;
      _roadEtaMinutes = null;
      _loadRoadRoute();
    }
  }

  bool get _pickupApproach =>
      widget.originLatitude != null &&
      widget.originLongitude != null &&
      widget.pickupLatitude != null &&
      widget.pickupLongitude != null;

  Future<void> _loadRoadRoute() async {
    final requestVersion = ++_routeRequestVersion;
    if (!widget.showMap) return;
    final pLat =
        _pickupApproach ? widget.originLatitude : widget.pickupLatitude;
    final pLon =
        _pickupApproach ? widget.originLongitude : widget.pickupLongitude;
    final dLat =
        _pickupApproach ? widget.pickupLatitude : widget.deliveryLatitude;
    final dLon =
        _pickupApproach ? widget.pickupLongitude : widget.deliveryLongitude;
    if (pLat == null ||
        pLon == null ||
        dLat == null ||
        dLon == null ||
        routeDistanceMeters(pLat, pLon, dLat, dLon) <=
            minimumRouteDistanceMeters) {
      return;
    }
    _loadingRoute = true;
    try {
      final json = await _getRoadRoute(pLat, pLon, dLat, dLon);
      final routes = json['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty)
        throw const FormatException('Route unavailable');
      final route = routes.first as Map<String, dynamic>;
      final geometry = route['geometry'] as Map<String, dynamic>;
      final coordinates = geometry['coordinates'] as List<dynamic>;
      if (!mounted || requestVersion != _routeRequestVersion) return;
      if (coordinates.length < 2)
        throw const FormatException('Route geometry unavailable');
      final points = coordinates.map((raw) {
        final pair = raw as List<dynamic>;
        return _GeoPoint(
            (pair[1] as num).toDouble(), (pair[0] as num).toDouble());
      }).toList(growable: false);
      final parsedSteps = _parseNavSteps(route, widget.deliveryTitle);
      setState(() {
        _roadRoute = points;
        _navSteps = parsedSteps;
        _routeUnavailable = false;
        _roadDistanceKm = (route['distance'] as num).toDouble() / 1000;
        _roadEtaMinutes =
            math.max(1, ((route['duration'] as num).toDouble() / 60).round());
      });
      widget.onRouteLoaded?.call([
        for (final p in points) (latitude: p.latitude, longitude: p.longitude),
      ]);
    } catch (_) {
      if (mounted && requestVersion == _routeRequestVersion) {
        setState(() => _routeUnavailable = true);
      }
    } finally {
      if (mounted && requestVersion == _routeRequestVersion) {
        setState(() => _loadingRoute = false);
      }
    }
  }

  Future<Map<String, dynamic>> _getRoadRoute(
    double startLat,
    double startLon,
    double endLat,
    double endLon,
  ) async {
    if (widget.navigationPreview) {
      try {
        return await AuthService().driverRoadRoute(
          startLatitude: startLat,
          startLongitude: startLon,
          endLatitude: endLat,
          endLongitude: endLon,
        );
      } on AuthException {
        // Keep browser routing available on older API deployments or when the backend's network is down.
      }
    }
    final urls = [
      Uri.https(
        'router.project-osrm.org',
        '/route/v1/driving/$startLon,$startLat;$endLon,$endLat',
        {'overview': 'full', 'geometries': 'geojson', 'steps': 'true'},
      ),
      Uri.https(
        'routing.openstreetmap.de',
        '/routed-car/route/v1/driving/$startLon,$startLat;$endLon,$endLat',
        {'overview': 'full', 'geometries': 'geojson', 'steps': 'true'},
      ),
    ];
    for (final uri in urls) {
      try {
        final response = await http.get(uri, headers: const {
          'Accept': 'application/json'
        }).timeout(const Duration(seconds: 7));
        if (response.statusCode == 200) {
          final parsed = jsonDecode(response.body) as Map<String, dynamic>;
          final routes = parsed['routes'] as List<dynamic>?;
          if (routes != null && routes.isNotEmpty) return parsed;
        }
      } catch (_) {}
    }
    throw const FormatException('Route unavailable');
  }

  void _retryRoadRoute() {
    setState(() {
      _routeUnavailable = false;
      _loadingRoute = true;
    });
    _loadRoadRoute();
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
      decoration: AppDeco.card(radius: widget.fillViewport ? 0 : 24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Animated Route Canvas ─────────────────────────────────
          if (widget.showMap)
            if (widget.fillViewport)
              Expanded(child: _mapPane())
            else
              SizedBox(
                  height: widget.navigationPreview ? 300 : 210,
                  child: _mapPane()),

          if (widget.navigationPreview && _loadingRoute)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Đang tìm đường theo mạng lưới giao thông…'),
            ),
          if (widget.navigationPreview && _routeUnavailable)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  const Text('Chưa tải được tuyến đường.'),
                  TextButton(
                      onPressed: _retryRoadRoute,
                      child: const Text('Tải lại tuyến')),
                ],
              ),
            ),
          if (!widget.navigationPreview) ...[
            // ── Step Progress Bar ─────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: _RouteStepper(activeStep: step, isRide: widget.isRide),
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
                    badge: widget.pickupPinLabel ?? 'ĐIỂM LẤY HÀNG',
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
                                Icon(
                                    widget.isRide
                                        ? Icons.two_wheeler_rounded
                                        : Icons.delivery_dining_rounded,
                                    color: AppColors.gold,
                                    size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    const {
                                      'pending_assignment',
                                      'searching_driver',
                                      'driver_proposed',
                                      'driver_assigned',
                                      'driver_accepted',
                                      'pickup_in_progress',
                                    }.contains(widget.status)
                                        ? (widget.isRide
                                            ? 'Đang chờ tài xế đón bạn'
                                            : 'Đang chờ shipper lấy hàng')
                                        : widget.driverName != null
                                            ? 'Tài xế: ${widget.driverName}${widget.driverPlate != null ? ' • ${widget.driverPlate}' : ''}'
                                            : (widget.isRide
                                                ? 'Theo dõi trạng thái chuyến xe ở trên'
                                                : 'Theo dõi trạng thái giao hàng ở trên'),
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
                    badge: widget.deliveryPinLabel ?? 'ĐIỂM GIAO HÀNG',
                    title: widget.deliveryTitle,
                    subtitle: widget.deliveryAddress,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  _LiveNavState? _computeLiveNav() {
    final road = _roadRoute;
    final dLat = widget.driverLatitude;
    final dLon = widget.driverLongitude;
    if (road == null || road.length < 2 || dLat == null || dLon == null) {
      return null;
    }
    final driver = _GeoPoint(dLat, dLon);
    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < road.length; i++) {
      final dist = routeDistanceMeters(
          dLat, dLon, road[i].latitude, road[i].longitude);
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    final traveled = <_GeoPoint>[
      ...road.sublist(0, bestIdx + 1),
      driver,
    ];
    final remaining = <_GeoPoint>[
      driver,
      if (bestIdx + 1 < road.length) ...road.sublist(bestIdx + 1),
    ];

    var remainingMeters = 0.0;
    for (var i = 0; i < remaining.length - 1; i++) {
      remainingMeters += routeDistanceMeters(
        remaining[i].latitude,
        remaining[i].longitude,
        remaining[i + 1].latitude,
        remaining[i + 1].longitude,
      );
    }

    var heading = 0.0;
    for (var i = 1; i < remaining.length; i++) {
      final a = _world(driver, 16);
      final b = _world(remaining[i], 16);
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      if (dx * dx + dy * dy > 4) {
        // Arrow points up (-Y), so add pi/2 to atan2(dy, dx).
        heading = math.atan2(dy, dx) + math.pi / 2;
        break;
      }
    }

    final totalKm = _roadDistanceKm ?? 0;
    final totalEta = _roadEtaMinutes ?? 1;
    final remKm = remainingMeters / 1000.0;
    final remEta = totalKm > 0.05
        ? math.max(1, (totalEta * (remKm / totalKm)).round())
        : (remainingMeters < 120 ? 0 : 1);

    _NavStep? nextStep;
    double? distToTurn;
    if (_navSteps.isNotEmpty) {
      for (final step in _navSteps) {
        final stepIdx = _nearestIndex(road, step.location);
        if (stepIdx > bestIdx + 1) {
          nextStep = step;
          var dist = routeDistanceMeters(
            dLat,
            dLon,
            road[math.min(bestIdx + 1, road.length - 1)].latitude,
            road[math.min(bestIdx + 1, road.length - 1)].longitude,
          );
          for (var i = bestIdx + 1; i < stepIdx && i < road.length - 1; i++) {
            dist += routeDistanceMeters(
              road[i].latitude,
              road[i].longitude,
              road[i + 1].latitude,
              road[i + 1].longitude,
            );
          }
          distToTurn = dist;
          break;
        }
      }
      nextStep ??= _navSteps.last;
      distToTurn ??= remainingMeters;
    }

    return _LiveNavState(
      traveled: traveled,
      remaining: remaining,
      remainingMeters: remainingMeters,
      remainingEtaMinutes: remEta,
      headingRadians: heading,
      nextStep: nextStep,
      distanceToTurnMeters: distToTurn,
    );
  }

  int _nearestIndex(List<_GeoPoint> road, _GeoPoint target) {
    var bestIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < road.length; i++) {
      final d = routeDistanceMeters(
          target.latitude, target.longitude, road[i].latitude, road[i].longitude);
      if (d < bestDist) {
        bestDist = d;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  String _fmtDist(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  Widget _mapPane() {
    final liveNav = _computeLiveNav();
    final showTurnBanner =
        widget.navigationPreview && !widget.customerOverview && liveNav != null;
    final String liveDistLabel;
    final String liveEtaLabel;
    if (widget.customerOverview && liveNav != null) {
      if (liveNav.remainingMeters < 500) {
        liveDistLabel = 'Gần tới nơi';
        liveEtaLabel = '~1 phút';
      } else {
        final approxKm = (liveNav.remainingMeters / 1000).clamp(0.5, 999.0);
        liveDistLabel = '~${approxKm < 2 ? approxKm.toStringAsFixed(1) : approxKm.round().toString()} km';
        liveEtaLabel = '~${liveNav.remainingEtaMinutes} phút';
      }
    } else {
      liveDistLabel = liveNav != null
          ? _fmtDist(liveNav.remainingMeters)
          : (widget.distanceText ??
              (_roadDistanceKm == null
                  ? '-- km'
                  : '${_roadDistanceKm!.toStringAsFixed(1)} km'));
      liveEtaLabel = liveNav != null
          ? (liveNav.remainingMeters < 100
              ? 'Đã tới'
              : '${liveNav.remainingEtaMinutes} phút')
          : (widget.etaText ??
              (_roadEtaMinutes == null ? '-- phút' : '$_roadEtaMinutes phút'));
    }

    return Stack(
      children: [
        Positioned.fill(child: _buildMap(liveNav)),
        if (showTurnBanner)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0A4D3C).withValues(alpha: .94),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: .55),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      liveNav.remainingMeters <= 120
                          ? Icons.flag_rounded
                          : (liveNav.nextStep?.icon ?? Icons.straight_rounded),
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          liveNav.remainingMeters <= 120
                              ? 'Đã tới ${widget.deliveryTitle}'
                              : (liveNav.nextStep?.instruction ??
                                  'Đi theo tuyến đường tới ${widget.deliveryTitle}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          liveNav.remainingMeters <= 120
                              ? 'Bạn có thể chụp ảnh minh chứng ngay bây giờ'
                              : '${liveNav.distanceToTurnMeters != null ? 'Còn ${_fmtDist(liveNav.distanceToTurnMeters!)} tới ngã rẽ · ' : ''}Tổng còn $liveDistLabel • $liveEtaLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: .86),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!showTurnBanner &&
            (_roadDistanceKm != null ||
                widget.distanceText != null ||
                widget.etaText != null))
          Positioned(
            top: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: .82),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: .12)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.route_rounded,
                      color: AppColors.gold, size: 13),
                  const SizedBox(width: 5),
                  Text(
                    '$liveDistLabel • $liveEtaLabel',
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
        if (!widget.navigationPreview && _pickupApproach)
          const Positioned(
            left: 16,
            bottom: 51,
            child: _PinTag(
                label: 'TÀI XẾ',
                color: AppColors.gold,
                icon: Icons.delivery_dining_rounded),
          ),
        if (!widget.navigationPreview &&
            widget.pickupLatitude != null &&
            widget.pickupLongitude != null)
          Positioned(
            left: 16,
            bottom: 24,
            child: _PinTag(
              label: widget.pickupPinLabel ?? 'ĐIỂM LẤY',
              color: AppColors.accent,
              icon: Icons.storefront_rounded,
            ),
          ),
        if (!widget.navigationPreview &&
            widget.deliveryLatitude != null &&
            widget.deliveryLongitude != null)
          Positioned(
            right: 16,
            bottom: 24,
            child: _PinTag(
              label: widget.deliveryPinLabel ?? 'ĐIỂM GIAO',
              color: AppColors.success,
              icon: Icons.flag_rounded,
            ),
          ),
      ],
    );
  }

  Widget _buildMap(_LiveNavState? liveNav) {
    final pLat = widget.pickupLatitude;
    final pLon = widget.pickupLongitude;
    final dLat = widget.deliveryLatitude;
    final dLon = widget.deliveryLongitude;
    final pickup = pLat == null || pLon == null ? null : _GeoPoint(pLat, pLon);
    final delivery =
        dLat == null || dLon == null ? null : _GeoPoint(dLat, dLon);
    if (pickup == null && delivery == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text('Chưa có tọa độ lấy hoặc giao hàng.',
              textAlign: TextAlign.center),
        ),
      );
    }
    final origin = widget.driverLatitude != null && widget.driverLongitude != null
        ? _GeoPoint(widget.driverLatitude!, widget.driverLongitude!)
        : (_pickupApproach
            ? _GeoPoint(widget.originLatitude!, widget.originLongitude!)
            : null);
    final road = _roadRoute;
    return _OpenStreetRoadMap(
      points: liveNav?.remaining ??
          road ??
          [
            if (origin != null) origin,
            if (pickup != null) pickup,
            if (delivery != null) delivery
          ],
      traveledPoints: liveNav?.traveled ?? const [],
      pickup: pickup,
      delivery: delivery,
      origin: origin,
      driverHeadingRadians: liveNav?.headingRadians ?? 0.0,
      followDriver: widget.customerOverview ? false : widget.followDriver,
      pickupPinLabel: widget.pickupPinLabel ??
          (widget.navigationPreview ? 'XUẤT PHÁT' : 'ĐIỂM LẤY'),
      deliveryPinLabel: widget.deliveryPinLabel ??
          (widget.navigationPreview ? 'ĐIỂM ĐẾN' : 'ĐIỂM GIAO'),
      showGeofence500m: widget.showGeofence500m,
      geofenceSatisfied: widget.geofenceSatisfied,
      interactive: widget.fillViewport,
      hasRoadRoute: road != null,
      customerOverview: widget.customerOverview,
    );
  }
}

class _NavStep {
  const _NavStep({
    required this.location,
    required this.instruction,
    required this.icon,
  });

  final _GeoPoint location;
  final String instruction;
  final IconData icon;
}

class _LiveNavState {
  const _LiveNavState({
    required this.traveled,
    required this.remaining,
    required this.remainingMeters,
    required this.remainingEtaMinutes,
    required this.headingRadians,
    required this.nextStep,
    required this.distanceToTurnMeters,
  });

  final List<_GeoPoint> traveled;
  final List<_GeoPoint> remaining;
  final double remainingMeters;
  final int remainingEtaMinutes;
  final double headingRadians;
  final _NavStep? nextStep;
  final double? distanceToTurnMeters;
}

List<_NavStep> _parseNavSteps(
    Map<String, dynamic> route, String destinationTitle) {
  final legs = route['legs'] as List<dynamic>?;
  if (legs == null || legs.isEmpty) return const [];
  final rawSteps =
      (legs.first as Map<String, dynamic>)['steps'] as List<dynamic>?;
  if (rawSteps == null) return const [];
  final result = <_NavStep>[];
  for (final raw in rawSteps) {
    final step = raw as Map<String, dynamic>;
    final maneuver = step['maneuver'] as Map<String, dynamic>? ?? const {};
    final loc = maneuver['location'] as List<dynamic>?;
    if (loc == null || loc.length < 2) continue;
    final point = _GeoPoint(
      (loc[1] as num).toDouble(),
      (loc[0] as num).toDouble(),
    );
    final type = (maneuver['type'] ?? '').toString();
    final modifier = (maneuver['modifier'] ?? '').toString();
    final roadName = (step['name'] ?? '').toString().trim();
    final intoRoad = roadName.isNotEmpty ? ' vào $roadName' : '';
    final alongRoad = roadName.isNotEmpty ? ' theo $roadName' : '';

    final (String text, IconData icon) = switch (type) {
      'arrive' => ('Sắp tới $destinationTitle', Icons.flag_rounded),
      'roundabout' || 'rotary' => (
          'Vào vòng xuyến$intoRoad',
          Icons.roundabout_right_rounded
        ),
      'depart' => ('Xuất phát$alongRoad', Icons.navigation_rounded),
      _ => switch (modifier) {
          'left' || 'sharp left' => ('Rẽ trái$intoRoad', Icons.turn_left_rounded),
          'slight left' => (
              'Chếch sang trái$intoRoad',
              Icons.turn_slight_left_rounded
            ),
          'right' || 'sharp right' => (
              'Rẽ phải$intoRoad',
              Icons.turn_right_rounded
            ),
          'slight right' => (
              'Chếch sang phải$intoRoad',
              Icons.turn_slight_right_rounded
            ),
          'uturn' => ('Quay đầu$intoRoad', Icons.u_turn_left_rounded),
          _ => ('Đi thẳng$alongRoad', Icons.straight_rounded),
        },
    };
    result.add(_NavStep(location: point, instruction: text, icon: icon));
  }
  return result;
}

const _osmTileTemplate = String.fromEnvironment(
  'OSM_TILE_URL_TEMPLATE',
  defaultValue: 'https://a.tile.openstreetmap.fr/osmfr/{z}/{x}/{y}.png',
);

String _osmTileUrl(int z, int x, int y) => _osmTileTemplate
    .replaceAll('{z}', '$z')
    .replaceAll('{x}', '$x')
    .replaceAll('{y}', '$y');

String _backendTileUrl(int z, int x, int y) =>
    '${AuthService.apiBaseUrl}/locations/map-tiles/$z/$x/$y.png';

class _OsmTile extends StatelessWidget {
  const _OsmTile({
    super.key,
    required this.z,
    required this.x,
    required this.y,
    this.onUnavailable,
  });

  final int z, x, y;
  final VoidCallback? onUnavailable;

  @override
  Widget build(BuildContext context) => Image.network(
        _osmTileUrl(z, x, y),
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (_, __, ___) => Image.network(
          _backendTileUrl(z, x, y),
          fit: BoxFit.cover,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) {
            onUnavailable?.call();
            return const ColoredBox(color: Color(0xFF173251));
          },
        ),
      );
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
            final half =
                Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
            final center =
                _world(_GeoPoint(_center.latitude, _center.longitude), _zoom);
            final origin = center - half;
            final end = center + half;
            final tileCount = 1 << _zoom;
            final point = widget.initialPoint;
            final marker = point == null
                ? null
                : _world(_GeoPoint(point.latitude, point.longitude), _zoom) -
                    origin;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (event) => setState(() {
                      final current = _world(
                          _GeoPoint(_center.latitude, _center.longitude),
                          _zoom);
                      _center = _fromWorld(current - event.delta);
                    }),
                    onTapUp: (event) => Navigator.pop(
                      context,
                      _fromWorld(origin + event.localPosition),
                    ),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        const Positioned.fill(
                            child: ColoredBox(color: Color(0xFF173251))),
                        for (var x = (origin.dx / 256).floor();
                            x <= (end.dx / 256).floor();
                            x++)
                          for (var y = math.max(0, (origin.dy / 256).floor());
                              y <=
                                  math.min(
                                      tileCount - 1, (end.dy / 256).floor());
                              y++)
                            Positioned(
                              left: x * 256 - origin.dx,
                              top: y * 256 - origin.dy,
                              width: 256,
                              height: 256,
                              child: _OsmTile(z: _zoom, x: x % tileCount, y: y),
                            ),
                        if (marker != null)
                          Positioned(
                            left: marker.dx - 16,
                            top: marker.dy - 32,
                            child: const Icon(Icons.location_on,
                                size: 32, color: Colors.redAccent),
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
                        onPressed:
                            _zoom < 19 ? () => setState(() => _zoom++) : null,
                        icon: const Icon(Icons.add),
                      ),
                      IconButton(
                        tooltip: 'Thu nhỏ',
                        onPressed:
                            _zoom > 3 ? () => setState(() => _zoom--) : null,
                        icon: const Icon(Icons.remove),
                      ),
                    ]),
                  ),
                ),
              ],
            );
          }),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy')),
        ],
      );
}

Offset _world(_GeoPoint point, int zoom) {
  final scale = 256.0 * (1 << zoom);
  final x = (point.longitude + 180) / 360 * scale;
  final lat = point.latitude.clamp(-85.0511, 85.0511) * math.pi / 180;
  final y =
      (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * scale;
  return Offset(x, y);
}

class _OpenStreetRoadMap extends StatefulWidget {
  const _OpenStreetRoadMap({
    required this.points,
    this.traveledPoints = const [],
    required this.pickup,
    required this.delivery,
    required this.origin,
    this.driverHeadingRadians = 0.0,
    this.followDriver = false,
    required this.pickupPinLabel,
    required this.deliveryPinLabel,
    required this.showGeofence500m,
    required this.geofenceSatisfied,
    required this.interactive,
    required this.hasRoadRoute,
    this.customerOverview = false,
  });
  final List<_GeoPoint> points;
  final List<_GeoPoint> traveledPoints;
  final _GeoPoint? pickup;
  final _GeoPoint? delivery;
  final _GeoPoint? origin;
  final double driverHeadingRadians;
  final bool followDriver;
  final String pickupPinLabel;
  final String deliveryPinLabel;
  final bool showGeofence500m;
  final bool geofenceSatisfied;
  final bool hasRoadRoute;
  final bool interactive;
  final bool customerOverview;

  @override
  State<_OpenStreetRoadMap> createState() => _OpenStreetRoadMapState();
}

class _OpenStreetRoadMapState extends State<_OpenStreetRoadMap> {
  bool _tilesUnavailable = false;
  bool _vectorReady = false;
  bool _vectorFailed = false;

  String get _vectorPayload => jsonEncode({
        'type': 'shipmatch-trip-map',
        'line': [
          if (widget.hasRoadRoute)
            for (final point in widget.points)
              [point.longitude, point.latitude],
        ],
        'pins': [
          if (widget.origin case final origin?)
            {
              'kind': 'driver',
              'label': 'Tài xế',
              'point': [origin.longitude, origin.latitude]
            },
          if (widget.pickup case final pickup?)
            {
              'kind': 'pickup',
              'label': 'Điểm xuất phát',
              'point': [pickup.longitude, pickup.latitude]
            },
          if (widget.delivery case final delivery?)
            {
              'kind': 'delivery',
              'label': 'Điểm đến',
              'point': [delivery.longitude, delivery.latitude]
            },
        ],
      });
  int _tileRetry = 0;
  int? _manualZoom;
  Offset? _manualCenter;
  bool _userDetachedFollow = false;
  int _scaleStartZoom = 15;
  Offset? _lastFocalPoint;

  @override
  void didUpdateWidget(covariant _OpenStreetRoadMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.followDriver && widget.followDriver) {
      _userDetachedFollow = false;
      _manualCenter = null;
      _manualZoom = null;
    }
  }

  int get _maxZoom => widget.customerOverview ? 14 : 19;

  void _zoomBy(int step, int currentZoom, Offset currentCenter) {
    final zoom = (currentZoom + step).clamp(1, _maxZoom);
    if (zoom == currentZoom) return;
    final scale = math.pow(2, zoom - currentZoom).toDouble();
    setState(() {
      _manualZoom = zoom;
      _manualCenter = currentCenter * scale;
      _userDetachedFollow = true;
      _tilesUnavailable = false;
    });
  }

  void _pan(Offset delta, int zoom, Offset visibleCenter) {
    final worldSize = 256.0 * (1 << zoom);
    setState(() {
      _manualZoom = zoom;
      _userDetachedFollow = true;
      final center = (_manualCenter ?? visibleCenter) - delta;
      _manualCenter =
          Offset(center.dx % worldSize, center.dy.clamp(0.0, worldSize - 1));
    });
  }

  void _onScaleStart(ScaleStartDetails details, int zoom) {
    _scaleStartZoom = zoom;
    _lastFocalPoint = details.localFocalPoint;
  }

  void _onScaleUpdate(
      ScaleUpdateDetails details, int currentZoom, Offset currentCenter) {
    final focal = details.localFocalPoint;
    final delta = _lastFocalPoint == null ? Offset.zero : focal - _lastFocalPoint!;
    _lastFocalPoint = focal;
    if (delta != Offset.zero) {
      _pan(delta, currentZoom, currentCenter);
    }
    if (details.pointerCount >= 2 && details.scale != 1.0) {
      final zoomDelta = (math.log(details.scale) / math.ln2).round();
      final targetZoom = (_scaleStartZoom + zoomDelta).clamp(1, _maxZoom);
      if (targetZoom != currentZoom) {
        final activeCenter = _manualCenter ?? currentCenter;
        _zoomBy(targetZoom - currentZoom, currentZoom, activeCenter);
      }
    }
  }

  void _reportTileFailure(int attempt) {
    if (_tilesUnavailable) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && attempt == _tileRetry && !_tilesUnavailable) {
        setState(() => _tilesUnavailable = true);
      }
    });
  }

  Future<void> _retryTiles(
      List<({int x, int y})> visibleTiles, int zoom) async {
    final attempt = _tileRetry;
    await Future.wait([
      for (final tile in visibleTiles) ...[
        NetworkImage(_osmTileUrl(zoom, tile.x, tile.y),
                webHtmlElementStrategy: WebHtmlElementStrategy.prefer)
            .evict(),
        NetworkImage(_backendTileUrl(zoom, tile.x, tile.y),
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback)
            .evict(),
      ],
    ]);
    if (!mounted || attempt != _tileRetry) return;
    setState(() {
      _tilesUnavailable = false;
      _vectorReady = false;
      _vectorFailed = false;
      _tileRetry++;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final bounds = [
            ...widget.points,
            if (widget.origin != null) widget.origin!,
            if (widget.pickup != null) widget.pickup!,
            if (widget.delivery != null) widget.delivery!,
          ];
          var zoom = _manualZoom ?? 1;
          final Offset center;
          final autoFollow = widget.followDriver &&
              widget.origin != null &&
              !_userDetachedFollow &&
              _manualCenter == null;
          if (_manualCenter != null) {
            center = _manualCenter!;
          } else if (autoFollow) {
            zoom = _manualZoom ?? 16;
            center = _world(widget.origin!, zoom);
          } else {
            final fitMax = widget.customerOverview ? 14 : 17;
            for (var candidate = fitMax; candidate >= 1; candidate--) {
              final pixels = bounds.map((p) => _world(p, candidate));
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
            final worlds = bounds.map((p) => _world(p, zoom)).toList();
            final minX = worlds.map((p) => p.dx).reduce(math.min);
            final maxX = worlds.map((p) => p.dx).reduce(math.max);
            final minY = worlds.map((p) => p.dy).reduce(math.min);
            final maxY = worlds.map((p) => p.dy).reduce(math.max);
            center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
          }
          final leftWorld = center.dx - size.width / 2;
          final topWorld = center.dy - size.height / 2;
          final firstTileX = (leftWorld / 256).floor();
          final lastTileX = ((leftWorld + size.width) / 256).ceil() - 1;
          final tileCount = 1 << zoom;
          final firstTileY = math.max(0, (topWorld / 256).floor());
          final lastTileY = math.min(
              tileCount - 1, ((topWorld + size.height) / 256).ceil() - 1);
          final attempt = _tileRetry;
          final tryVector = kIsWeb &&
              widget.interactive &&
              _tilesUnavailable &&
              !_vectorFailed;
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
                    child: _OsmTile(
                      key: ValueKey((zoom, x, y, attempt)),
                      z: zoom,
                      x: x % tileCount,
                      y: y,
                      onUnavailable: () => _reportTileFailure(attempt),
                    ),
                  ),
              Positioned.fill(
                child: Listener(
                  onPointerSignal: widget.interactive
                      ? (event) {
                          if (event is PointerScrollEvent &&
                              event.scrollDelta.dy != 0) {
                            _zoomBy(
                              event.scrollDelta.dy < 0 ? 1 : -1,
                              zoom,
                              center,
                            );
                          }
                        }
                      : null,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: widget.interactive
                        ? (details) => _onScaleStart(details, zoom)
                        : null,
                    onScaleUpdate: widget.interactive
                        ? (details) => _onScaleUpdate(details, zoom, center)
                        : null,
                    onScaleEnd: widget.interactive
                        ? (_) => _lastFocalPoint = null
                        : null,
                    onDoubleTap: widget.interactive
                        ? () => _zoomBy(1, zoom, center)
                        : null,
                    child: CustomPaint(
                      painter: _RoadRoutePainter(
                        points: widget.points,
                        traveledPoints: widget.traveledPoints,
                        pickup: widget.pickup,
                        delivery: widget.delivery,
                        origin: widget.origin,
                        driverHeadingRadians: widget.driverHeadingRadians,
                        pickupPinLabel: widget.pickupPinLabel,
                        deliveryPinLabel: widget.deliveryPinLabel,
                        showGeofence500m: widget.showGeofence500m,
                        geofenceSatisfied: widget.geofenceSatisfied,
                        zoom: zoom,
                        leftWorld: leftWorld,
                        topWorld: topWorld,
                        hasRoadRoute: widget.hasRoadRoute,
                        customerOverview: widget.customerOverview,
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.interactive && !_vectorReady)
                Positioned(
                  right: 12,
                  bottom: 58,
                  child: Material(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                    elevation: 3,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          tooltip: 'Phóng to',
                          onPressed:
                              zoom < 19 ? () => _zoomBy(1, zoom, center) : null,
                          icon: const Icon(Icons.add)),
                      IconButton(
                          tooltip: 'Thu nhỏ',
                          onPressed:
                              zoom > 1 ? () => _zoomBy(-1, zoom, center) : null,
                          icon: const Icon(Icons.remove)),
                      if (widget.origin != null)
                        IconButton(
                            tooltip: 'Bám theo vị trí',
                            onPressed: () => setState(() {
                                  _userDetachedFollow = false;
                                  _manualZoom = 16;
                                  _manualCenter = null;
                                  _tilesUnavailable = false;
                                }),
                            icon: Icon(
                              Icons.navigation_rounded,
                              color: autoFollow
                                  ? AppColors.accent
                                  : AppColors.textPrimary,
                            )),
                      IconButton(
                          tooltip: 'Vừa tuyến đường',
                          onPressed: () => setState(() {
                                _userDetachedFollow = true;
                                _manualZoom = null;
                                _manualCenter = null;
                                _tilesUnavailable = false;
                              }),
                          icon: const Icon(Icons.center_focus_strong_outlined)),
                    ]),
                  ),
                ),
              if (_tilesUnavailable && !_vectorReady)
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 55,
                  child: Center(
                      child: Material(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          Text(
                              tryVector
                                  ? 'Đang thử nền bản đồ dự phòng…'
                                  : 'Nền bản đồ chưa tải được',
                              style: const TextStyle(fontSize: 11)),
                          TextButton(
                            onPressed: () => _retryTiles([
                              for (var x = firstTileX; x <= lastTileX; x++)
                                for (var y = firstTileY; y <= lastTileY; y++)
                                  (x: x % tileCount, y: y),
                            ], zoom),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )),
                ),
              if (tryVector)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !_vectorReady,
                    child: Opacity(
                      opacity: _vectorReady ? 1 : .01,
                      child: KeyedSubtree(
                        key: ValueKey(attempt),
                        child: vectorMapFallback(
                          payload: _vectorPayload,
                          onReady: () => setState(() => _vectorReady = true),
                          onFailure: () => setState(() {
                            _vectorReady = false;
                            _vectorFailed = true;
                          }),
                        ),
                      ),
                    ),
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
    this.traveledPoints = const [],
    required this.pickup,
    required this.delivery,
    required this.origin,
    this.driverHeadingRadians = 0.0,
    required this.pickupPinLabel,
    required this.deliveryPinLabel,
    required this.showGeofence500m,
    required this.geofenceSatisfied,
    required this.zoom,
    required this.leftWorld,
    required this.topWorld,
    required this.hasRoadRoute,
    this.customerOverview = false,
  });
  final List<_GeoPoint> points;
  final List<_GeoPoint> traveledPoints;
  final _GeoPoint? pickup;
  final _GeoPoint? delivery;
  final _GeoPoint? origin;
  final double driverHeadingRadians;
  final String pickupPinLabel;
  final String deliveryPinLabel;
  final bool showGeofence500m;
  final bool geofenceSatisfied;
  final int zoom;
  final double leftWorld;
  final double topWorld;
  final bool hasRoadRoute;
  final bool customerOverview;

  Offset _screen(_GeoPoint point) {
    final scale = 256.0 * math.pow(2, zoom).toDouble();
    final x = (point.longitude + 180) / 360 * scale - leftWorld;
    final lat = point.latitude.clamp(-85.0511, 85.0511) * math.pi / 180;
    final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) /
            2 *
            scale -
        topWorld;
    return Offset(x, y);
  }

  double _metersToPixels(double meters, double latitude) {
    final latRad = latitude.clamp(-85.0, 85.0) * math.pi / 180;
    final metersPerPixel =
        156543.03392 * math.cos(latRad) / math.pow(2, zoom).toDouble();
    return meters / metersPerPixel;
  }

  void _drawFlagPin(
    Canvas canvas,
    Offset base, {
    required Color color,
    required String label,
    required bool isDestination,
  }) {
    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: base.translate(0, 2), width: 18, height: 7),
      Paint()..color = Colors.black.withValues(alpha: .32),
    );
    // Anchor dot
    canvas.drawCircle(base, 5.5, Paint()..color = Colors.white);
    canvas.drawCircle(base, 3.6, Paint()..color = color);

    // Flagpole
    const poleHeight = 34.0;
    final poleTop = base.translate(0, -poleHeight);
    canvas.drawLine(
      base,
      poleTop,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      base,
      poleTop,
      Paint()
        ..color = const Color(0xFF102A43)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Pennant / Flag banner
    final flagPath = Path()
      ..moveTo(poleTop.dx, poleTop.dy)
      ..lineTo(poleTop.dx + 26, poleTop.dy + 5)
      ..lineTo(poleTop.dx + (isDestination ? 20 : 26), poleTop.dy + 11)
      ..lineTo(poleTop.dx + 26, poleTop.dy + 17)
      ..lineTo(poleTop.dx, poleTop.dy + 19)
      ..close();
    canvas.drawPath(
      flagPath.shift(const Offset(1, 2)),
      Paint()..color = Colors.black.withValues(alpha: .28),
    );
    canvas.drawPath(flagPath, Paint()..color = color);
    canvas.drawPath(
      flagPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );

    // Pole tip knob
    canvas.drawCircle(poleTop, 3.0, Paint()..color = Colors.white);
    canvas.drawCircle(poleTop, 1.8, Paint()..color = color);

    // Pill label above flag
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: poleTop.translate(10, -11),
        width: textPainter.width + 12,
        height: textPainter.height + 6,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      pillRect.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: .28),
    );
    canvas.drawRRect(pillRect, Paint()..color = color);
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = Colors.white.withValues(alpha: .9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    textPainter.paint(
      canvas,
      Offset(
        pillRect.left + 6,
        pillRect.top + 3,
      ),
    );
  }

  void _drawDriverMarker(Canvas canvas, Offset center) {
    if (customerOverview) {
      // Soft approximate zone ring (simulated location, not exact street GPS)
      canvas.drawCircle(
        center,
        30,
        Paint()..color = const Color(0xFF146BE8).withValues(alpha: .16),
      );
      canvas.drawCircle(
        center,
        30,
        Paint()
          ..color = const Color(0xFF146BE8).withValues(alpha: .42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawCircle(
        center,
        10,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        center,
        7,
        Paint()..color = const Color(0xFF146BE8),
      );
      return;
    }

    // Directional navigation cone + glowing halo (no text label)
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(driverHeadingRadians);
    final cone = Path()
      ..moveTo(0, 0)
      ..lineTo(-16, -34)
      ..arcToPoint(
        const Offset(16, -34),
        radius: const Radius.circular(24),
      )
      ..close();
    canvas.drawPath(
      cone,
      Paint()..color = const Color(0xFF146BE8).withValues(alpha: .22),
    );
    canvas.restore();

    // Soft pulse ring
    canvas.drawCircle(
      center,
      20,
      Paint()..color = const Color(0xFF146BE8).withValues(alpha: .18),
    );
    // Drop shadow
    canvas.drawCircle(
      center.translate(0, 2),
      14,
      Paint()..color = Colors.black.withValues(alpha: .28),
    );
    // Navigation puck
    canvas.drawCircle(
      center,
      14,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      center,
      11,
      Paint()..color = const Color(0xFF146BE8),
    );
    // Rotated direction arrow inside
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(driverHeadingRadians);
    final arrow = Path()
      ..moveTo(0, -7.2)
      ..lineTo(6.2, 5.6)
      ..lineTo(0, 2.5)
      ..lineTo(-6.2, 5.6)
      ..close();
    canvas.drawPath(arrow, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 500m geofence circle around destination
    if (showGeofence500m && delivery != null) {
      final destCenter = _screen(delivery!);
      final radiusPx =
          _metersToPixels(500, delivery!.latitude).clamp(22.0, 220.0);
      final ringColor = geofenceSatisfied ? AppColors.success : AppColors.warning;
      canvas.drawCircle(
        destCenter,
        radiusPx,
        Paint()..color = ringColor.withValues(alpha: .16),
      );
      canvas.drawCircle(
        destCenter,
        radiusPx,
        Paint()
          ..color = ringColor.withValues(alpha: .78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    // Faint traveled trail behind driver so the shrinking route ahead stands out
    if (hasRoadRoute && traveledPoints.length >= 2) {
      final traveledPath = Path();
      for (var i = 0; i < traveledPoints.length; i++) {
        final p = _screen(traveledPoints[i]);
        if (i == 0) {
          traveledPath.moveTo(p.dx, p.dy);
        } else {
          traveledPath.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        traveledPath,
        Paint()
          ..color = Colors.blueGrey.withValues(alpha: .32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = _screen(points[i]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    if (hasRoadRoute && points.length >= 2) {
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withValues(alpha: .92)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
      canvas.drawPath(
          path,
          Paint()
            ..color = AppColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }

    if (pickup != null) {
      _drawFlagPin(
        canvas,
        _screen(pickup!),
        color: const Color(0xFF008CA9),
        label: pickupPinLabel,
        isDestination: false,
      );
    }
    if (delivery != null) {
      _drawFlagPin(
        canvas,
        _screen(delivery!),
        color: const Color(0xFF079067),
        label: deliveryPinLabel,
        isDestination: true,
      );
    }
    if (origin != null) {
      _drawDriverMarker(canvas, _screen(origin!));
    }
  }

  @override
  bool shouldRepaint(covariant _RoadRoutePainter oldDelegate) => true;
}

class _PinTag extends StatelessWidget {
  const _PinTag({required this.label, required this.color, required this.icon});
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
  const _RouteStepper({required this.activeStep, this.isRide = false});
  final int activeStep;
  final bool isRide;

  @override
  Widget build(BuildContext context) {
    final labels = isRide
        ? const ['Đặt xe', 'Nhận chuyến', 'Đón khách', 'Đang đi', 'Hoàn tất']
        : const ['Tạo đơn', 'Nhận đơn', 'Lấy hàng', 'Đang giao', 'Hoàn tất'];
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
