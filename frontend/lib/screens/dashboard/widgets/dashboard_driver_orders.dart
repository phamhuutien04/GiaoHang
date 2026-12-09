part of '../dashboard_screen.dart';

double? _tripCoordinate(Object? value, double limit) {
  final coordinate = double.tryParse('$value');
  return coordinate != null && coordinate.isFinite && coordinate.abs() <= limit
      ? coordinate
      : null;
}

bool _isRideTrip(Map<String, dynamic> trip) {
  if (trip['isRide'] == true) return true;
  final desc = (trip['packageDescription'] ?? '').toString().trim().toLowerCase();
  return desc.startsWith('[đặt xe') ||
      desc.contains('chuyến xe di chuyển') ||
      desc.startsWith('đặt xe');
}

class _DriverOrdersView extends StatefulWidget {
  const _DriverOrdersView({
    required this.onOpenMap,
    required this.onDelivered,
  });

  final ValueChanged<int> onOpenMap;
  final VoidCallback onDelivered;

  @override
  State<_DriverOrdersView> createState() => _DriverOrdersViewState();
}

class _DriverOrdersViewState extends State<_DriverOrdersView> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile;
  late Future<List<dynamic>> _offers;
  late Future<List<dynamic>> _activity;
  bool _saving = false;
  String _historyFilter = 'all';
  int _visibleHistoryCount = 4;

  String _formatVnd(double amount) {
    final s = amount.toStringAsFixed(0);
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  Future<String?> _selectDriverReason({required bool rejectingOffer}) async {
    final reasons = rejectingOffer
        ? const [
            'Điểm lấy quá xa',
            'Không phù hợp với lộ trình',
            'Không đủ thời gian thực hiện',
            'Phương tiện không phù hợp',
            'Lý do khác',
          ]
        : const [
            'Xe gặp sự cố',
            'Không liên hệ được khách hàng',
            'Không thể đến điểm lấy',
            'Có tình huống khẩn cấp',
            'Lý do khác',
          ];
    return showModalBottomSheet<String>(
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
              Text(rejectingOffer ? 'Lý do từ chối chuyến' : 'Lý do hủy chuyến',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              ...reasons.map((reason) => ListTile(
                    leading: Icon(Icons.radio_button_unchecked_rounded,
                        color: AppColors.textSecondary),
                    title: Text(reason,
                        style: GoogleFonts.inter(
                            color: AppColors.textPrimary, fontSize: 13)),
                    onTap: () => Navigator.pop(sheetContext, reason),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  double _grossFee(Map<String, dynamic> item) {
    final gross = double.tryParse((item['deliveryFee'] ?? '').toString());
    if (gross != null && gross > 0) return gross;
    return double.tryParse((item['driverEarning'] ?? 0).toString()) ?? 0;
  }

  double _netEarning(Map<String, dynamic> item) {
    final direct = double.tryParse((item['driverEarning'] ?? '').toString());
    if (direct != null) return direct;
    final gross = double.tryParse((item['deliveryFee'] ?? 0).toString()) ?? 0;
    return (gross * 0.8).roundToDouble();
  }

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() {
        _profile = _auth.driverProfile();
        _offers = _auth.driverOffers();
        _activity = _auth.driverActivity();
      });

  Future<void> _setOnline(bool online) async {
    setState(() => _saving = true);
    try {
      if (online) {
        final location = await getCurrentBrowserLocation();
        await _auth.updateDriverLocation(
          location['latitude']!,
          location['longitude']!,
          location['accuracy'] ?? 0,
        );
      }
      await _auth.setDriverAvailability(online);
      _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, profileSnapshot) {
          final profile =
              profileSnapshot.data?['profile'] as Map<String, dynamic>? ??
                  profileSnapshot.data;
          final online =
              profile?['isAvailable'] == 1 || profile?['isAvailable'] == true;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lịch sử & Thống kê',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                        Text('Tổng hợp thu nhập và các chuyến giao của bạn',
                            style: GoogleFonts.inter(
                                color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _setOnline(!online),
                    icon: Icon(online
                        ? Icons.gps_fixed_rounded
                        : Icons.gps_off_rounded),
                    label: Text(online ? 'Đang online' : 'Bật nhận chuyến'),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          online ? AppColors.success : AppColors.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: AppDeco.card(),
                child: Row(children: [
                  Icon(online ? Icons.radar_rounded : Icons.location_disabled,
                      color: online ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      online
                          ? 'GPS đang hoạt động · Hệ thống đang tìm chuyến gần nhất'
                          : 'Bạn đang offline và sẽ không nhận được đề nghị chuyến',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 22),
              Text('Đề nghị chuyến gần bạn',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _offers,
                builder: (context, snapshot) {
                  final offers = snapshot.data ?? [];
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.accent));
                  }
                  if (offers.isEmpty) {
                    return _EmptyCard(
                      icon: Icons.near_me_outlined,
                      text: online
                          ? 'Chưa có chuyến nào trong phạm vi 5 km.'
                          : 'Bật nhận chuyến để xem đơn gần bạn.',
                    );
                  }
                  return Column(
                    children: offers.map((raw) {
                      final offer = raw as Map<String, dynamic>;
                      final match =
                          offer['matching'] as Map<String, dynamic>? ?? {};
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: AppDeco.card(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(offer['orderCode'].toString(),
                                      style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w800))),
                              Text('${_grossFee(offer).toStringAsFixed(0)} đ',
                                  style: GoogleFonts.inter(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w900)),
                            ]),
                            const SizedBox(height: 10),
                            Text('● ${offer['pickupAddress']}',
                                style: GoogleFonts.inter(
                                    color: AppColors.textSecondary,
                                    fontSize: 12)),
                            const SizedBox(height: 6),
                            Text('● ${offer['deliveryAddress']}',
                                style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 12)),
                            const SizedBox(height: 12),
                            Row(children: [
                              Expanded(
                                child: Text(
                                  '${match['distanceKm'] ?? '?'} km · ${match['etaMinutes'] ?? '?'} phút đến điểm lấy',
                                  style: GoogleFonts.inter(
                                      color: AppColors.success,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  final reason = await _selectDriverReason(
                                      rejectingOffer: true);
                                  if (reason == null) return;
                                  await _auth.rejectDriverOffer(
                                      (offer['id'] as num).toInt(), reason);
                                  _reload();
                                },
                                child: const Text('Từ chối'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () async {
                                  await _auth.acceptDriverOffer(
                                      (offer['id'] as num).toInt());
                                  _reload();
                                },
                                child: const Text('Nhận chuyến'),
                              ),
                            ]),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 18),
              // ── Thống kê chuyến giao ──────────────────
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, snapshot) {
                  final allTrips = (snapshot.data ?? [])
                      .whereType<Map<String, dynamic>>()
                      .toList();
                  final now = DateTime.now();
                  var totalEarned = 0.0;
                  var todayEarned = 0.0;
                  var deliveredCount = 0;
                  var activeCount = 0;
                  for (final t in allTrips) {
                    final st = (t['currentStatus'] ?? t['status'] ?? '')
                        .toString();
                    final net = _netEarning(t);
                    if (st == 'delivered') {
                      deliveredCount++;
                      totalEarned += net;
                      final dt = DateTime.tryParse(
                          (t['deliveredAt'] ?? t['createdAt'] ?? '')
                              .toString());
                      if (dt != null) {
                        final local = dt.toLocal();
                        if (local.year == now.year &&
                            local.month == now.month &&
                            local.day == now.day) {
                          todayEarned += net;
                        }
                      }
                    } else if (const {
                      'driver_accepted',
                      'pickup_in_progress',
                      'picked_up',
                      'delivery_in_progress',
                    }.contains(st)) {
                      activeCount++;
                    }
                  }
                  final cards = [
                    MetricCard(
                      icon: Icons.payments_rounded,
                      label: 'Tổng thu nhập',
                      value: _formatVnd(totalEarned),
                      hint: '$deliveredCount chuyến hoàn tất',
                      accentColor: AppColors.success,
                    ),
                    MetricCard(
                      icon: Icons.today_rounded,
                      label: 'Hôm nay',
                      value: _formatVnd(todayEarned),
                      hint: 'thu nhập trong ngày',
                      accentColor: AppColors.gold,
                    ),
                    MetricCard(
                      icon: Icons.local_shipping_rounded,
                      label: 'Đang thực hiện',
                      value: '$activeCount',
                      hint: 'tổng ${allTrips.length} chuyến',
                      accentColor: AppColors.accent,
                    ),
                  ];
                  return LayoutBuilder(builder: (context, constraints) {
                    const gap = 10.0;
                    final cols = constraints.maxWidth >= 560 ? 3 : 2;
                    final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final c in cards) SizedBox(width: w, child: c),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _DriverStatsCharts(
                          trips: allTrips,
                          netEarningOf: _netEarning,
                          formatVnd: _formatVnd,
                        ),
                      ],
                    );
                  });
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text('Lịch sử chuyến giao',
                        style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Tải lại',
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppColors.accent, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final item in const [
                    ('all', 'Tất cả'),
                    ('active', 'Đang chạy'),
                    ('delivered', 'Hoàn tất'),
                    ('cancelled', 'Đã hủy'),
                  ])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: _historyFilter == item.$1,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _historyFilter = item.$1;
                        _visibleHistoryCount = 4;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, snapshot) {
                  final rawTrips = (snapshot.data ?? [])
                      .whereType<Map<String, dynamic>>()
                      .where((t) =>
                          (t['currentStatus'] ?? t['status'] ?? '')
                              .toString() !=
                          'driver_proposed')
                      .toList();
                  final trips = rawTrips.where((t) {
                    final st = (t['currentStatus'] ?? t['status'] ?? '')
                        .toString();
                    return switch (_historyFilter) {
                      'active' => const {
                          'driver_accepted',
                          'pickup_in_progress',
                          'picked_up',
                          'delivery_in_progress',
                        }.contains(st),
                      'delivered' => st == 'delivered',
                      'cancelled' => st == 'cancelled',
                      _ => true,
                    };
                  }).toList();
                  if (trips.isEmpty) {
                    return const _EmptyCard(
                        icon: Icons.history_rounded,
                        text: 'Chưa có chuyến giao phù hợp.');
                  }
                  final shownTrips = trips.take(_visibleHistoryCount).toList();
                  final remainingTrips = trips.length - shownTrips.length;
                  return Column(
                      children: [
                    ...shownTrips.map((raw) {
                    final trip = raw;
                    final isRide = _isRideTrip(trip);
                    final status = trip['currentStatus']?.toString() ??
                        trip['status']?.toString() ??
                        '';
                    final statusLabel = switch (status) {
                      'driver_accepted' =>
                        isRide ? 'Đang đến điểm đón' : 'Đang đến điểm lấy',
                      'pickup_in_progress' =>
                        isRide ? 'Đã đến điểm đón' : 'Đã đến điểm lấy',
                      'picked_up' => isRide ? 'Đã đón khách' : 'Đã lấy hàng',
                      'delivery_in_progress' =>
                        isRide ? 'Đang chở khách' : 'Đang giao hàng',
                      'return_in_progress' => 'Đang quay về trả hàng',
                      'returned' => 'Đã trả hàng',
                      'delivered' =>
                        isRide ? 'Hoàn tất chuyến xe' : 'Giao hàng thành công',
                      'delivery_failed' || 'failed' => 'Giao thất bại',
                      'cancelled' => 'Đã hủy',
                      _ => status,
                    };
                    final actionLabel = switch (status) {
                      'driver_accepted' =>
                        isRide ? 'Xác nhận đã đến điểm đón' : 'Xác nhận đã đến điểm lấy',
                      'pickup_in_progress' =>
                        isRide ? 'Xác nhận đã đón khách' : 'Chụp minh chứng & Lấy hàng',
                      'picked_up' => isRide ? 'Bắt đầu chở khách' : 'Bắt đầu đi giao',
                      'delivery_in_progress' =>
                        isRide ? 'Hoàn tất chuyến xe' : 'Chụp minh chứng & Giao thành công',
                      _ => null,
                    };
                    final netFee = _netEarning(trip);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: AppDeco.card(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.delivery_dining_rounded,
                                color: AppColors.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                  trip['orderCode']?.toString() ??
                                      'Chuyến giao',
                                  style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Text('${netFee.toStringAsFixed(0)} đ',
                                style: GoogleFonts.inter(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w900)),
                          ]),
                          const SizedBox(height: 10),
                          Text(statusLabel,
                              style: GoogleFonts.inter(
                                  color: status == 'delivered'
                                      ? AppColors.success
                                      : AppColors.warning,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Text(
                            '${isRide ? 'Điểm đón' : 'Điểm lấy'}: ${trip['pickupAddress'] ?? 'Chưa cập nhật'}',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${isRide ? 'Điểm đến' : 'Điểm giao'}: ${trip['deliveryAddress'] ?? 'Chưa cập nhật'}',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 12),
                          ),
                          if (status == 'delivered') ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(children: [
                                const Icon(Icons.account_balance_wallet_rounded,
                                    color: AppColors.success, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                    'Thu nhập chuyến: ${netFee.toStringAsFixed(0)} đ',
                                    style: GoogleFonts.inter(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w800)),
                              ]),
                            ),
                          ],
                          if (actionLabel != null) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => widget
                                    .onOpenMap((trip['id'] as num).toInt()),
                                icon: const Icon(Icons.map_outlined),
                                label: const Text('Xem đường đi'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () async {
                                  String? proofImageBase64;
                                  String? note;
                                  if (!isRide &&
                                      (status == 'pickup_in_progress' ||
                                          status == 'delivery_in_progress')) {
                                    final isPickup =
                                        status == 'pickup_in_progress';
                                    final photo = await showProofPhotoDialog(
                                      context,
                                      isPickup: isPickup,
                                      orderCode: trip['orderCode']?.toString(),
                                      driverName:
                                          profile?['fullName']?.toString(),
                                      address: trip[isPickup
                                              ? 'pickupAddress'
                                              : 'deliveryAddress']
                                          ?.toString(),
                                      latitude: _tripCoordinate(
                                          trip[isPickup
                                              ? 'pickupLatitude'
                                              : 'deliveryLatitude'],
                                          90),
                                      longitude: _tripCoordinate(
                                          trip[isPickup
                                              ? 'pickupLongitude'
                                              : 'deliveryLongitude'],
                                          180),
                                    );
                                    if (photo == null || !context.mounted) {
                                      return;
                                    }
                                    proofImageBase64 = photo.base64DataUrl;
                                    note = photo.note;
                                  }
                                  try {
                                    final result =
                                        await _auth.advanceDriverOrder(
                                      (trip['id'] as num).toInt(),
                                      proofImageBase64: proofImageBase64,
                                      note: note,
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              result['message'].toString())),
                                    );
                                    if (result['currentStatus']?.toString() ==
                                        'delivered') {
                                      widget.onDelivered();
                                      return;
                                    }
                                    _reload();
                                  } on AuthException catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content: Text(error.message)));
                                    }
                                  }
                                },
                                icon: Icon(status == 'pickup_in_progress' ||
                                        status == 'delivery_in_progress'
                                    ? Icons.camera_alt_rounded
                                    : Icons.navigate_next_rounded),
                                label: Text(actionLabel),
                              ),
                            ),
                            if (status == 'driver_accepted' ||
                                status == 'pickup_in_progress') ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: TextButton.icon(
                                  onPressed: () async {
                                    final reason = await _selectDriverReason(
                                        rejectingOffer: false);
                                    if (reason == null) return;
                                    await _auth.cancelDriverOrder(
                                        (trip['id'] as num).toInt(), reason);
                                    _reload();
                                  },
                                  icon: const Icon(Icons.cancel_outlined,
                                      color: AppColors.error),
                                  label: Text('Hủy chuyến',
                                      style: GoogleFonts.inter(
                                          color: AppColors.error)),
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    );
                  }),
                    if (remainingTrips > 0 || _visibleHistoryCount > 4)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (remainingTrips > 0)
                              OutlinedButton.icon(
                                onPressed: () => setState(
                                    () => _visibleHistoryCount += 5),
                                icon: const Icon(Icons.expand_more_rounded,
                                    size: 18),
                                label: Text(
                                    'Xem thêm (còn $remainingTrips chuyến)'),
                              ),
                            if (remainingTrips > 0 &&
                                _visibleHistoryCount > 4)
                              const SizedBox(width: 8),
                            if (_visibleHistoryCount > 4)
                              TextButton.icon(
                                onPressed: () =>
                                    setState(() => _visibleHistoryCount = 4),
                                icon: const Icon(Icons.expand_less_rounded,
                                    size: 18),
                                label: const Text('Thu gọn'),
                              ),
                          ],
                        ),
                      ),
                  ]);
                },
              ),
            ],
          );
        },
      );
}

class _DriverStatsCharts extends StatelessWidget {
  const _DriverStatsCharts({
    required this.trips,
    required this.netEarningOf,
    required this.formatVnd,
  });

  final List<Map<String, dynamic>> trips;
  final double Function(Map<String, dynamic>) netEarningOf;
  final String Function(double) formatVnd;

  String _shortMoney(double v) {
    if (v <= 0) return '';
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}tr';
    if (v >= 1000) return '${(v / 1000).round()}k';
    return '${v.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );
    final dailyRevenue = List<double>.filled(7, 0);
    var delivered = 0;
    var active = 0;
    var cancelled = 0;

    for (final t in trips) {
      final st = (t['currentStatus'] ?? t['status'] ?? '').toString();
      if (st == 'delivered') {
        delivered++;
        final dt = DateTime.tryParse(
          (t['deliveredAt'] ?? t['createdAt'] ?? '').toString(),
        )?.toLocal();
        if (dt != null) {
          final day = DateTime(dt.year, dt.month, dt.day);
          final diff = today.difference(day).inDays;
          if (diff >= 0 && diff < 7) {
            dailyRevenue[6 - diff] += netEarningOf(t);
          }
        }
      } else if (st == 'cancelled') {
        cancelled++;
      } else if (const {
        'driver_accepted',
        'pickup_in_progress',
        'picked_up',
        'delivery_in_progress',
      }.contains(st)) {
        active++;
      }
    }

    final total7Days = dailyRevenue.fold<double>(0, (a, b) => a + b);
    final maxDaily = dailyRevenue.fold<double>(0, (a, b) => a > b ? a : b);
    final totalTrips = delivered + active + cancelled;
    final completionRate =
        totalTrips == 0 ? 0 : ((delivered / totalTrips) * 100).round();

    final barChart = Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded,
                  color: AppColors.accent, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Thu nhập 7 ngày gần nhất',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                formatVnd(total7Days),
                style: GoogleFonts.inter(
                  color: AppColors.success,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 145,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) {
                final val = dailyRevenue[i];
                final frac = maxDaily > 0 ? (val / maxDaily).clamp(0.0, 1.0) : 0.0;
                final isToday = i == 6;
                final d = days[i];
                final label = isToday ? 'Nay' : '${d.day}/${d.month}';
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 16,
                          child: Text(
                            _shortMoney(val),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: isToday
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: val > 0 ? (0.14 + frac * 0.86) : 0.06,
                              widthFactor: 0.72,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(8),
                                    bottom: Radius.circular(3),
                                  ),
                                  gradient: val > 0
                                      ? LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: isToday
                                              ? const [
                                                  Color(0xFF079067),
                                                  Color(0xFF10E89A),
                                                ]
                                              : const [
                                                  Color(0xFF006D9C),
                                                  Color(0xFF00D4FF),
                                                ],
                                        )
                                      : null,
                                  color: val > 0
                                      ? null
                                      : AppColors.textMuted
                                          .withValues(alpha: .18),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: GoogleFonts.inter(
                            color: isToday
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            fontSize: 10,
                            fontWeight:
                                isToday ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );

    final donutChart = Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.pie_chart_rounded,
                  color: AppColors.gold, size: 18),
              const SizedBox(width: 6),
              Text(
                'Tỉ lệ chuyến giao',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(112),
                      painter: _TripDonutPainter(
                        delivered: delivered,
                        active: active,
                        cancelled: cancelled,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$completionRate%',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'hoàn tất',
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LegendRow(
                      color: AppColors.success,
                      label: 'Hoàn tất',
                      count: delivered,
                      total: totalTrips,
                    ),
                    const SizedBox(height: 8),
                    _LegendRow(
                      color: AppColors.accent,
                      label: 'Đang chạy',
                      count: active,
                      total: totalTrips,
                    ),
                    const SizedBox(height: 8),
                    _LegendRow(
                      color: AppColors.error,
                      label: 'Đã hủy',
                      count: cancelled,
                      total: totalTrips,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 680) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 6, child: barChart),
            const SizedBox(width: 12),
            Expanded(flex: 5, child: donutChart),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          barChart,
          const SizedBox(height: 12),
          donutChart,
        ],
      );
    });
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.count,
    required this.total,
  });

  final Color color;
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0 : ((count / total) * 100).round();
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          '$count ($pct%)',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _TripDonutPainter extends CustomPainter {
  const _TripDonutPainter({
    required this.delivered,
    required this.active,
    required this.cancelled,
  });

  final int delivered;
  final int active;
  final int cancelled;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    final bgPaint = Paint()
      ..color = AppColors.textMuted.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(arcRect, 0, 6.2831853, false, bgPaint);

    final total = delivered + active + cancelled;
    if (total <= 0) return;

    final segments = [
      (delivered, AppColors.success),
      (active, AppColors.accent),
      (cancelled, AppColors.error),
    ];
    var startAngle = -1.5707963; // -pi/2 (top)
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * 6.2831853;
      final paint = Paint()
        ..color = seg.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(arcRect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _TripDonutPainter oldDelegate) =>
      oldDelegate.delivered != delivered ||
      oldDelegate.active != active ||
      oldDelegate.cancelled != cancelled;
}
