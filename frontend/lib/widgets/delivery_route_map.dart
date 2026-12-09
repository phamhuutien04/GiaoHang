import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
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
    this.showMap = true,
    this.navigationPreview = false,
    this.fillViewport = false,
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
  final bool showMap;
  final bool navigationPreview;
  final bool fillViewport;

  @override
  State<DeliveryRouteCard> createState() => _DeliveryRouteCardState();
}

class _DeliveryRouteCardState extends State<DeliveryRouteCard> {
  List<_GeoPoint>? _roadRoute;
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
      setState(() {
        _roadRoute = points;
        _routeUnavailable = false;
        _roadDistanceKm = (route['distance'] as num).toDouble() / 1000;
        _roadEtaMinutes =
            math.max(1, ((route['duration'] as num).toDouble() / 60).round());
      });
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
    final uri = Uri.https(
      'router.project-osrm.org',
      '/route/v1/driving/$startLon,$startLat;$endLon,$endLat',
      {'overview': 'full', 'geometries': 'geojson'},
    );
    final response = await http.get(uri, headers: const {
      'Accept': 'application/json'
    }).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw const FormatException('Route unavailable');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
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
                                      'pending_assignment',
                                      'searching_driver',
                                      'driver_proposed',
                                      'driver_assigned',
                                      'driver_accepted',
                                      'pickup_in_progress',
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
        ],
      ),
    );
  }

  Widget _mapPane() => Stack(
        children: [
          Positioned.fill(child: _buildMap()),
          // Top-left live badge
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: .82),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: AppColors.accent.withValues(alpha: .4)),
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
          if (_roadDistanceKm != null ||
              widget.distanceText != null ||
              widget.etaText != null)
            Positioned(
              top: 14,
              right: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: .82),
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: .12)),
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
          if (_pickupApproach)
            const Positioned(
              left: 16,
              bottom: 51,
              child: _PinTag(
                  label: 'TÀI XẾ',
                  color: AppColors.gold,
                  icon: Icons.delivery_dining_rounded),
            ),
          if (widget.pickupLatitude != null && widget.pickupLongitude != null)
            Positioned(
              left: 16,
              bottom: 24,
              child: _PinTag(
                label: widget.navigationPreview ? 'XUẤT PHÁT' : 'ĐIỂM LẤY',
                color: AppColors.accent,
                icon: Icons.storefront_rounded,
              ),
            ),
          if (widget.deliveryLatitude != null &&
              widget.deliveryLongitude != null)
            Positioned(
              right: 16,
              bottom: 24,
              child: _PinTag(
                label: widget.navigationPreview ? 'ĐIỂM ĐẾN' : 'ĐIỂM GIAO',
                color: AppColors.success,
                icon: Icons.flag_rounded,
              ),
            ),
        ],
      );

  Widget _buildMap() {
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
    final origin = _pickupApproach
        ? _GeoPoint(widget.originLatitude!, widget.originLongitude!)
        : null;
    final road = _roadRoute;
    return _OpenStreetRoadMap(
      points: road ??
          [
            if (origin != null) origin,
            if (pickup != null) pickup,
            if (delivery != null) delivery
          ],
      pickup: pickup,
      delivery: delivery,
      origin: origin,
      interactive: widget.fillViewport,
      hasRoadRoute: road != null,
    );
  }
}

const _osmTileTemplate = String.fromEnvironment(
  'OSM_TILE_URL_TEMPLATE',
  defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
            final half =
                Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
            final center =
                _world(_GeoPoint(_center.latitude, _center.longitude), _zoom);
            final origin = center - half;
            final end = center + half;
            final tileCount = 1 << _zoom;
            final point = _point;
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
                    onTapUp: (event) => setState(() {
                      _point = _fromWorld(origin + event.localPosition);
                    }),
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
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy')),
          FilledButton(
            onPressed:
                _point == null ? null : () => Navigator.pop(context, _point),
            child: const Text('Dùng điểm đã ghim'),
          ),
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
    required this.pickup,
    required this.delivery,
    required this.origin,
    required this.interactive,
    required this.hasRoadRoute,
  });
  final List<_GeoPoint> points;
  final _GeoPoint? pickup;
  final _GeoPoint? delivery;
  final _GeoPoint? origin;
  final bool hasRoadRoute;
  final bool interactive;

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

  void _zoomBy(int step, int currentZoom, Offset currentCenter) {
    final zoom = (currentZoom + step).clamp(1, 19);
    if (zoom == currentZoom) return;
    final scale = math.pow(2, zoom - currentZoom).toDouble();
    setState(() {
      _manualZoom = zoom;
      _manualCenter = currentCenter * scale;
      _tilesUnavailable = false;
    });
  }

  void _pan(Offset delta, int zoom, Offset visibleCenter) {
    final worldSize = 256.0 * (1 << zoom);
    setState(() {
      _manualZoom = zoom;
      final center = (_manualCenter ?? visibleCenter) - delta;
      _manualCenter =
          Offset(center.dx % worldSize, center.dy.clamp(0.0, worldSize - 1));
    });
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
          if (_manualCenter != null) {
            center = _manualCenter!;
          } else {
            for (var candidate = 17; candidate >= 1; candidate--) {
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
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: widget.interactive
                      ? (details) => _pan(details.delta, zoom, center)
                      : null,
                  child: CustomPaint(
                    painter: _RoadRoutePainter(
                      points: widget.points,
                      pickup: widget.pickup,
                      delivery: widget.delivery,
                      origin: widget.origin,
                      zoom: zoom,
                      leftWorld: leftWorld,
                      topWorld: topWorld,
                      hasRoadRoute: widget.hasRoadRoute,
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
                      IconButton(
                          tooltip: 'Vừa tuyến đường',
                          onPressed: () => setState(() {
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
    required this.pickup,
    required this.delivery,
    required this.origin,
    required this.zoom,
    required this.leftWorld,
    required this.topWorld,
    required this.hasRoadRoute,
  });
  final List<_GeoPoint> points;
  final _GeoPoint? pickup;
  final _GeoPoint? delivery;
  final _GeoPoint? origin;
  final int zoom;
  final double leftWorld;
  final double topWorld;
  final bool hasRoadRoute;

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

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = _screen(points[i]);
      if (i == 0)
        path.moveTo(p.dx, p.dy);
      else
        path.lineTo(p.dx, p.dy);
    }
    if (hasRoadRoute)
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withValues(alpha: .9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    if (hasRoadRoute)
      canvas.drawPath(
          path,
          Paint()
            ..color = AppColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    void pin(_GeoPoint? point, Color color) {
      if (point == null) return;
      final center = _screen(point);
      canvas.drawCircle(center, 9, Paint()..color = Colors.white);
      canvas.drawCircle(center, 6, Paint()..color = color);
    }

    pin(origin, AppColors.gold);
    pin(pickup, AppColors.accent);
    pin(delivery, AppColors.success);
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
