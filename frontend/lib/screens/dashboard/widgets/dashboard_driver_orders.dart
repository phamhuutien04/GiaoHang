part of '../dashboard_screen.dart';

double? _tripCoordinate(Object? value, double limit) {
  final coordinate = double.tryParse('$value');
  return coordinate != null && coordinate.isFinite && coordinate.abs() <= limit
      ? coordinate
      : null;
}

class _DriverOrdersView extends StatefulWidget {
  const _DriverOrdersView({required this.onOpenMap});

  final ValueChanged<int> onOpenMap;

  @override
  State<_DriverOrdersView> createState() => _DriverOrdersViewState();
}

class _DriverOrdersViewState extends State<_DriverOrdersView> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile;
  late Future<List<dynamic>> _offers;
  late Future<List<dynamic>> _activity;
  bool _saving = false;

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
                    leading: const Icon(Icons.radio_button_unchecked_rounded,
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
                        Text('Trung tâm tài xế',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                        Text('Nhận chuyến trong bán kính 5 km quanh bạn',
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
                              Text('${offer['deliveryFee'] ?? 0} đ',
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
              const SizedBox(height: 22),
              Text('Chuyến của tôi',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, snapshot) {
                  final trips = snapshot.data ?? [];
                  if (trips.isEmpty) {
                    return const _EmptyCard(
                        icon: Icons.route_outlined,
                        text: 'Chưa có chuyến đang thực hiện.');
                  }
                  return Column(
                      children: trips.map((raw) {
                    final trip = raw as Map<String, dynamic>;
                    final status = trip['currentStatus']?.toString() ??
                        trip['status']?.toString() ??
                        '';
                    final statusLabel = switch (status) {
                      'driver_accepted' => 'Đang đến điểm lấy',
                      'pickup_in_progress' => 'Đã đến điểm lấy',
                      'picked_up' => 'Đã lấy hàng',
                      'delivery_in_progress' => 'Đang giao hàng',
                      'delivered' => 'Giao hàng thành công',
                      _ => status,
                    };
                    final actionLabel = switch (status) {
                      'driver_accepted' => 'Xác nhận đã đến',
                      'pickup_in_progress' => 'Xác nhận đã lấy hàng',
                      'picked_up' => 'Bắt đầu giao',
                      'delivery_in_progress' => 'Giao thành công',
                      _ => null,
                    };
                    final fee = double.tryParse(
                            (trip['deliveryFee'] ?? 0).toString()) ??
                        0;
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
                            Text('${fee.toStringAsFixed(0)} đ',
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
                            'Điểm lấy: ${trip['pickupAddress'] ?? 'Chưa cập nhật'}',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Điểm giao: ${trip['deliveryAddress'] ?? 'Chưa cập nhật'}',
                            style: const TextStyle(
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
                                    'Thu nhập chuyến: ${fee.toStringAsFixed(0)} đ',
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
                                  try {
                                    final result =
                                        await _auth.advanceDriverOrder(
                                            (trip['id'] as num).toInt());
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              result['message'].toString())),
                                    );
                                    _reload();
                                  } on AuthException catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content: Text(error.message)));
                                    }
                                  }
                                },
                                icon: Icon(status == 'delivery_in_progress'
                                    ? Icons.check_circle_rounded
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
                  }).toList());
                },
              ),
            ],
          );
        },
      );
}
