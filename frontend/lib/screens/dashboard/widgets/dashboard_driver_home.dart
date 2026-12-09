part of '../dashboard_screen.dart';

// ─── Driver Home ──────────────────────────────────────────────────────────────
class _DriverHome extends StatefulWidget {
  const _DriverHome({required this.name});
  final String name;
  @override
  State<_DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<_DriverHome> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _profile = _auth.driverProfile();
  late Future<List<dynamic>> _vehicles = _auth.driverVehicles();
  late Future<List<dynamic>> _activity = _auth.driverActivity();
  late Future<List<dynamic>> _offers = _auth.driverOffers();
  bool _savingAvailability = false;
  bool _locating = false;
  String? _currentLocation;

  Future<void> _updateCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final location = await getCurrentBrowserLocation();
      final latitude = location['latitude']!;
      final longitude = location['longitude']!;
      await _auth.updateDriverLocation(
        latitude,
        longitude,
        location['accuracy'] ?? 0,
      );
      if (!mounted) return;
      setState(() => _currentLocation =
          '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}');
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Không lấy được vị trí. Hãy cho phép quyền Vị trí trên Chrome.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _reload() => setState(() {
        _profile = _auth.driverProfile();
        _vehicles = _auth.driverVehicles();
        _activity = _auth.driverActivity();
        _offers = _auth.driverOffers();
      });

  Future<void> _toggleAvailability(bool current) async {
    setState(() => _savingAvailability = true);
    try {
      if (!current) {
        await _updateCurrentLocation();
      }
      await _auth.setDriverAvailability(!current);
      _reload();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(!current ? 'Đã bật trạng thái sẵn sàng.' : 'Đã tạm dừng nhận đơn.')));
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _savingAvailability = false);
    }
  }

  Future<void> _editPersonal() async {
    try {
      final user = await _auth.currentUser();
      if (!mounted) return;
      final saved = await showDialog<bool>(
          context: context, builder: (_) => _EditProfileDialog(user: user));
      if (saved == true) _reload();
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _profile,
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final approved = profile?['approvalStatus'] == 'approved';
          final available = profile?['isAvailable'] == 1 || profile?['isAvailable'] == true;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(
                    'Xin chào, ${widget.name} 👋',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                StatusBadge(
                  label: snapshot.hasError
                      ? 'Chưa tải được'
                      : approved
                          ? available ? 'Đang sẵn sàng' : 'Đang tạm nghỉ'
                          : 'Chờ duyệt',
                  color: approved && available ? AppColors.success : AppColors.warning,
                ),
              ]),
              const SizedBox(height: 20),

              // ── Driver hero banner ───────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: AppGradients.driverHero,
                  border: Border.all(
                      color: AppColors.textMuted.withValues(alpha: .2)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: .4),
                        blurRadius: 32,
                        offset: const Offset(0, 12))
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BẢNG ĐIỀU KHIỂN TÀI XẾ',
                        style: GoogleFonts.inter(
                          color: AppColors.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        )),
                    const SizedBox(height: 12),
                    Text(
                      approved
                          ? available
                              ? 'Bạn đang sẵn sàng cho chuyến giao mới.'
                              : 'Chủ động bật trạng thái khi bạn sẵn sàng chạy đơn.'
                          : 'Hoàn tất hồ sơ để bắt đầu hành trình.',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        height: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      approved
                          ? 'Theo dõi phương tiện và hoạt động giao hàng tại đây.'
                          : 'Hồ sơ tài xế cần được quản trị viên duyệt trước khi nhận đơn.',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary, height: 1.5, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent,
                      )
                    else if (snapshot.hasError)
                      OutlineGlowButton(
                          label: 'Tải lại hồ sơ',
                          icon: Icons.refresh_rounded,
                          onPressed: _reload,
                          height: 44)
                    else
                      GlowButton(
                        label: _savingAvailability
                            ? '...'
                            : available ? 'Tạm dừng nhận đơn' : 'Bật sẵn sàng',
                        icon: available
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        onPressed: _savingAvailability
                            ? null
                            : () => _toggleAvailability(available),
                        isLoading: _savingAvailability,
                        height: 46,
                        gradient: available
                            ? const LinearGradient(
                                colors: [
                                  AppColors.error,
                                  Color(0xFFCC2200)
                                ])
                            : null,
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: _locating ? null : _updateCurrentLocation,
                      icon: Icon(
                          _locating
                              ? Icons.sync_rounded
                              : Icons.my_location_rounded,
                          size: 16,
                          color: AppColors.success),
                      label: Text(
                          _locating
                              ? 'Đang lấy vị trí…'
                              : 'Cập nhật vị trí hiện tại',
                          style: GoogleFonts.inter(
                              color: AppColors.success, fontSize: 13)),
                    ),
                    TextButton.icon(
                      onPressed: _editPersonal,
                      icon: const Icon(Icons.edit_outlined,
                          size: 15, color: AppColors.accent),
                      label: Text('Thông tin cá nhân',
                          style: GoogleFonts.inter(
                              color: AppColors.accent, fontSize: 13)),
                    ),
                  ],
                ),
              ),
              if (_currentLocation != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: AppDeco.card(radius: 14),
                  child: Row(children: [
                    const Icon(Icons.location_on_rounded,
                        color: AppColors.success, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('GPS hiện tại: $_currentLocation',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 12)),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 18),

              // ── Metrics ──────────────────────────────
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  final vehicles = s.data ?? [];
                  final approved = vehicles
                      .where((v) =>
                          (v as Map<String, dynamic>)['reviewStatus'] ==
                          'approved')
                      .length;
                  final metrics = [
                    MetricCard(
                      icon: Icons.directions_car_outlined,
                      label: 'Phương tiện',
                      value: '$approved/${vehicles.length}',
                      hint: 'đã được duyệt',
                      accentColor: AppColors.accent,
                    ),
                    MetricCard(
                      icon: Icons.star_outline_rounded,
                      label: 'Đánh giá',
                      value: profile?['rating']?.toString() ?? '--',
                      hint: 'điểm tài xế',
                      accentColor: AppColors.gold,
                    ),
                    MetricCard(
                      icon: Icons.task_alt_rounded,
                      label: 'Hoàn tất',
                      value: profile?['completedOrders']?.toString() ?? '0',
                      hint: 'chuyến giao',
                      accentColor: AppColors.success,
                    ),
                  ];
                  return LayoutBuilder(builder: (context, constraints) {
                    const gap = 12.0;
                    final columns = ((constraints.maxWidth + gap) / 126).floor().clamp(1, 3);
                    final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final card in metrics) SizedBox(width: width, child: card),
                    ]);
                  });
                },
              ),
              const SizedBox(height: 22),

              // ── Vehicles ─────────────────────────────
              Row(children: [
                Expanded(
                  child: Text('Phương tiện của tôi',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      )),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _DriverVehicleForm(onSaved: _reload).show(context),
                  icon: const Icon(Icons.add, color: AppColors.accent, size: 16),
                  label: Text('Thêm xe',
                      style: GoogleFonts.inter(color: AppColors.accent)),
                ),
              ]),
              FutureBuilder<List<dynamic>>(
                future: _vehicles,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting)
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  if (s.hasError)
                    return Text('Không tải được danh sách phương tiện.',
                        style: GoogleFonts.inter(color: AppColors.textMuted));
                  final vehicles = s.data ?? [];
                  if (vehicles.isEmpty)
                    return _EmptyCard(
                        icon: Icons.directions_car_outlined,
                        text: 'Chưa đăng ký phương tiện.');
                  return Column(
                    children: vehicles.map((raw) {
                      final v = raw as Map<String, dynamic>;
                      final status = v['reviewStatus'] as String? ?? 'pending';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: AppDeco.card(),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.iconBox(
                                AppColors.accent.withValues(alpha: .12)),
                            child: const Icon(Icons.two_wheeler,
                                color: AppColors.accent, size: 20),
                          ),
                          title: Text(v['plateNumber'] as String? ?? 'Xe',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              )),
                          subtitle: Text(v['vehicleType'] as String? ?? '',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusBadge(
                                label: status == 'approved'
                                    ? 'Đã duyệt'
                                    : status == 'rejected'
                                        ? 'Từ chối'
                                        : 'Chờ duyệt',
                                color: status == 'approved'
                                    ? AppColors.success
                                    : status == 'rejected'
                                        ? AppColors.error
                                        : AppColors.warning,
                                small: true,
                              ),
                              PopupMenuButton<String>(
                                color: AppColors.surfaceElevated,
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _DriverVehicleForm(onSaved: _reload)
                                        .show(context, vehicle: v);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Chỉnh sửa',
                                        style: GoogleFonts.inter(
                                            color: AppColors.textPrimary)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 20),

              Text('Đơn gần bạn (trong 5 km)',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _offers,
                builder: (context, s) {
                  final offers = s.data ?? [];
                  if (s.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator(color: AppColors.accent);
                  }
                  if (offers.isEmpty) {
                    return _EmptyCard(
                        icon: Icons.near_me_outlined,
                        text: available
                            ? 'Đang tìm đơn trong bán kính 5 km.'
                            : 'Bật sẵn sàng để nhận đơn gần bạn.');
                  }
                  return Column(children: offers.map((raw) {
                    final offer = raw as Map<String, dynamic>;
                    final matching = offer['matching'] as Map<String, dynamic>? ?? {};
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: AppDeco.card(),
                      child: ListTile(
                        title: Text(offer['orderCode']?.toString() ?? 'Đơn giao',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${matching['distanceKm'] ?? '?'} km · khoảng ${matching['etaMinutes'] ?? '?'} phút đến điểm lấy',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary, fontSize: 12),
                        ),
                        trailing: FilledButton(
                          onPressed: () async {
                            await _auth.acceptDriverOffer(
                                (offer['id'] as num).toInt());
                            _reload();
                          },
                          child: const Text('Nhận đơn'),
                        ),
                      ),
                    );
                  }).toList());
                },
              ),
              const SizedBox(height: 20),

              // ── Recent activity ───────────────────────
              Text('Hoạt động gần đây',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 10),
              FutureBuilder<List<dynamic>>(
                future: _activity,
                builder: (context, s) {
                  if (s.connectionState == ConnectionState.waiting)
                    return LinearProgressIndicator(
                        backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                        color: AppColors.accent);
                  if (s.hasError)
                    return _EmptyCard(
                        icon: Icons.history, text: 'Không tải được lịch sử.');
                  final orders = s.data ?? [];
                  if (orders.isEmpty)
                    return _EmptyCard(
                        icon: Icons.route_outlined,
                        text: 'Chuyến giao hoàn tất sẽ hiển thị tại đây.');
                  return Column(
                    children: orders.take(5).map((raw) {
                      final o = raw as Map<String, dynamic>;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: AppDeco.card(),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: AppDeco.iconBox(
                                AppColors.accent.withValues(alpha: .12)),
                            child: const Icon(Icons.local_shipping_outlined,
                                color: AppColors.accent, size: 18),
                          ),
                          title: Text(o['orderCode'] as String? ?? 'Đơn giao',
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(o['status'] as String? ?? '',
                              style: GoogleFonts.inter(
                                  color: AppColors.textSecondary, fontSize: 12)),
                          trailing: Text(
                            '${o['deliveryFee'] ?? 0} đ',
                            style: GoogleFonts.inter(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      );
}
