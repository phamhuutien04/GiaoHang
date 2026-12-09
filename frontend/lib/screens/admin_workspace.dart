import 'package:flutter/material.dart';

import '../services/auth_service.dart';

const _sections = {
  'overview': 'Tổng quan',
  'orders': 'Đơn hàng hệ thống',
  'users': 'Tài khoản',
  'payments': 'Thanh toán',
  'wallets': 'Ví điện tử',
  'transactions': 'Giao dịch ví',
  'vnpay': 'VNPay',
  'reviews': 'Đánh giá',
  'management': 'Quản lý và xét duyệt',
};
const _navigation = {
  'Vận hành': {
    'overview': Icons.space_dashboard_outlined,
    'orders': Icons.local_shipping_outlined,
    'users': Icons.group_outlined,
    'management': Icons.fact_check_outlined,
    'reviews': Icons.star_border_rounded,
  },
  'Tài chính': {
    'payments': Icons.credit_card_outlined,
    'wallets': Icons.account_balance_wallet_outlined,
    'transactions': Icons.swap_horiz_rounded,
    'vnpay': Icons.account_balance_outlined,
  },
};

const _descriptions = {
  'overview': 'Theo dõi tình hình giao hàng, tài khoản và dòng tiền.',
  'orders': 'Tìm đơn hàng và kiểm tra trạng thái, địa chỉ, lịch sử giao nhận.',
  'users': 'Tra cứu thông tin và trạng thái tài khoản.',
  'management': 'Xét duyệt hồ sơ tài xế, phương tiện và xử lý tài khoản.',
  'reviews': 'Tra cứu điểm và nhận xét sau giao hàng.',
  'payments': 'Kiểm tra các khoản thanh toán theo đơn hàng.',
  'wallets': 'Tra cứu số dư và trạng thái ví của người dùng.',
  'transactions': 'Đối chiếu các giao dịch làm thay đổi số dư ví.',
  'vnpay': 'Tra cứu giao dịch qua cổng thanh toán VNPay.',
};

const _fields = {
  'code': 'Mã đơn',
  'fullName': 'Họ tên',
  'customer': 'Khách hàng',
  'driver': 'Tài xế',
  'status': 'Trạng thái',
  'fee': 'Cước giao',
  'cod': 'Thu hộ',
  'amount': 'Số tiền',
  'phone': 'Điện thoại',
  'email': 'Email',
  'role': 'Vai trò',
  'balance': 'Số dư',
  'balanceBefore': 'Số dư trước',
  'balanceAfter': 'Số dư sau',
  'reference': 'Mã giao dịch',
  'method': 'Hình thức',
  'bank': 'Ngân hàng',
  'createdAt': 'Ngày tạo',
  'paidAt': 'Ngày thanh toán',
  'reviewed': 'Người được đánh giá',
  'rating': 'Điểm',
  'comment': 'Nhận xét',
  'pickupName': 'Người gửi',
  'pickupPhone': 'Điện thoại gửi',
  'pickupAddress': 'Địa chỉ lấy hàng',
  'deliveryName': 'Người nhận',
  'deliveryPhone': 'Điện thoại nhận',
  'deliveryAddress': 'Địa chỉ giao',
  'description': 'Mô tả',
  'weight': 'Khối lượng (kg)',
  'notes': 'Ghi chú',
  'deliveredAt': 'Ngày giao xong',
  'quantity': 'Số lượng',
  'label': 'Nhãn',
  'contactName': 'Người liên hệ',
  'contactPhone': 'Điện thoại',
  'addressLine': 'Địa chỉ',
  'ward': 'Phường/xã',
  'district': 'Quận/huyện',
  'city': 'Tỉnh/thành phố',
  'oldStatus': 'Trạng thái cũ',
  'newStatus': 'Trạng thái mới',
  'reason': 'Lý do',
};
const _values = {
  'pending': 'Đang chờ',
  'pending_assignment': 'Chờ phân công',
  'matching': 'Đang tìm tài xế',
  'searching_driver': 'Đang tìm tài xế',
  'driver_proposed': 'Đã đề xuất tài xế',
  'assigned': 'Đã phân công',
  'driver_accepted': 'Tài xế đã nhận',
  'pickup_in_progress': 'Đang đến lấy hàng',
  'picked_up': 'Đã lấy hàng',
  'in_transit': 'Đang giao',
  'delivery_in_progress': 'Đang giao',
  'delivered': 'Đã giao',
  'failed': 'Thất bại',
  'cancelled': 'Đã hủy',
  'completed': 'Hoàn tất',
  'success': 'Thành công',
  'active': 'Hoạt động',
  'locked': 'Đã khóa',
  'disabled': 'Đã khóa',
  'admin': 'Quản trị viên',
  'customer': 'Khách hàng',
  'driver': 'Tài xế',
  'business': 'Doanh nghiệp',
  'employee': 'Nhân viên',
};
const _tableColumns = {
  'orders': ['code', 'customer', 'driver', 'status', 'fee', 'createdAt'],
  'users': ['fullName', 'email', 'role', 'status'],
  'wallets': ['fullName', 'email', 'balance', 'status'],
  'payments': ['code', 'reference', 'amount', 'method', 'status'],
  'transactions': ['fullName', 'method', 'amount', 'balanceAfter', 'status'],
  'vnpay': ['reference', 'fullName', 'bank', 'amount', 'status'],
  'reviews': ['code', 'customer', 'reviewed', 'rating', 'comment'],
};

const _metrics = {
  'orders': 'Tổng đơn hàng',
  'users': 'Tài khoản',
  'availableDrivers': 'Tài xế sẵn sàng',
  'businesses': 'Doanh nghiệp',
  'applications': 'Hồ sơ chờ duyệt',
  'vehicles': 'Xe chờ duyệt',
  'allApplications': 'Tổng hồ sơ tài xế',
  'allVehicles': 'Tổng phương tiện',
  'payments': 'Thanh toán đơn',
  'wallets': 'Ví điện tử',
  'transactions': 'Giao dịch ví',
  'vnpay': 'Giao dịch VNPay',
  'reviews': 'Đánh giá',
  'services': 'Cấu hình giá',
  'discounts': 'Mã giảm giá',
  'prohibitedGoods': 'Hàng hạn chế',
};

List<Map<String, dynamic>> _rows(Object? data) =>
    data is List ? data.whereType<Map<String, dynamic>>().toList() : [];

String _format(Object? value, [String key = '']) {
  if (value == null) return '—';
  if (key.endsWith('At')) {
    final date = DateTime.tryParse('$value')?.toLocal();
    if (date != null) return '${date.day}/${date.month}/${date.year}';
  }

  if (const ['fee', 'cod', 'amount', 'balance', 'balanceBefore', 'balanceAfter']
      .contains(key)) {
    final n = num.tryParse('$value');
    if (n != null) {
      final digits = n.round().toString().replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (_) => '.',
          );
      return '$digits ₫';
    }
  }
  return _values[value] ?? '$value';
}

class AdminWorkspace extends StatefulWidget {
  const AdminWorkspace(
      {super.key,
      required this.name,
      required this.onLogout,
      required this.management});

  final String name;
  final VoidCallback onLogout;
  final Widget management;

  @override
  State<AdminWorkspace> createState() => _AdminWorkspaceState();
}

class _AdminWorkspaceState extends State<AdminWorkspace> {
  bool? _darkOverride;
  bool get _dark =>
      _darkOverride ??
      MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  ColorScheme get _scheme => _dark
      ? const ColorScheme.dark(
          primary: Color(0xFF79ABFF),
          surface: Color(0xFF131E31),
          onSurface: Color(0xFFF0F5FF),
          onSurfaceVariant: Color(0xFFABBBD5),
          outlineVariant: Color(0xFF2D3D58),
          secondaryContainer: Color(0xFF203653),
        )
      : const ColorScheme.light(
          primary: Color(0xFF2459C4),
          surface: Colors.white,
          onSurface: Color(0xFF182744),
          onSurfaceVariant: Color(0xFF4D6080),
          outlineVariant: Color(0xFFD9E2F2),
          secondaryContainer: Color(0xFFE7EFFF),
        );
  Color get _background =>
      _dark ? const Color(0xFF0D1525) : const Color(0xFFF2F5FB);
  Color get _panel => _scheme.surface;
  Color get _muted => _scheme.onSurfaceVariant;
  Color get _border => _scheme.outlineVariant;
  Color get _accent => _scheme.primary;
  ThemeData get _theme => ThemeData(
        useMaterial3: true,
        colorScheme: _scheme,
        scaffoldBackgroundColor: _background,
        cardTheme:
            CardThemeData(color: _panel, surfaceTintColor: Colors.transparent),
        dialogTheme: DialogThemeData(
            backgroundColor: _panel, surfaceTintColor: Colors.transparent),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
        ),
      );

  final _auth = AuthService();
  final _search = TextEditingController();
  String _section = 'overview', _query = '', _status = '';
  int _page = 1, _days = 30;
  String _chartSeries = 'orderDays';
  late Future<Map<String, dynamic>> _future = _fetch();

  Future<Map<String, dynamic>> _fetch() => _section == 'overview'
      ? _auth.adminOverview(_days)
      : _auth.adminRecords(_section, _page, _query, _status);

  void _select(String section) {
    if (_section == section) return;
    setState(() {
      _section = section;
      _search.clear();
      _query = '';
      _status = '';
      _page = 1;
      if (section != 'management') _future = _fetch();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _menu({required bool drawer}) {
    return ColoredBox(
      color: _panel,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 14, 18),
              child: Row(children: [
                const _AdminIcon(Icons.local_shipping_outlined),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('ShipMatch',
                          style: TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w800)),
                      Text('Quản trị hệ thống',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: _muted)),
                    ])),
              ]),
            ),
            Divider(height: 1, color: _border),
            Expanded(
                child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              children: [
                for (final group in _navigation.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 16, 0, 7),
                    child: Text(group.key,
                        style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                  for (final item in group.value.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: ListTile(
                        dense: true,
                        minTileHeight: 43,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9)),
                        selected: item.key == _section,
                        selectedColor: _accent,
                        selectedTileColor: _scheme.secondaryContainer,
                        iconColor: _muted,
                        leading: Icon(item.value, size: 19),
                        title: Text(_sections[item.key]!,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        onTap: () {
                          if (drawer) Navigator.pop(context);
                          _select(item.key);
                        },
                      ),
                    ),
                ],
              ],
            )),
            Divider(height: 1, color: _border),
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: CircleAvatar(
                  backgroundColor: _scheme.secondaryContainer,
                  foregroundColor: _accent,
                  child: const Icon(Icons.person_outline)),
              title: Text(widget.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('Quản trị viên',
                  style: TextStyle(color: _muted, fontSize: 12)),
              trailing: IconButton(
                  tooltip: 'Đăng xuất',
                  onPressed: widget.onLogout,
                  icon: const Icon(Icons.logout, size: 20)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tools() => IconButton(
        tooltip:
            _dark ? 'Chuyển sang giao diện sáng' : 'Chuyển sang giao diện tối',
        onPressed: () => setState(() => _darkOverride = !_dark),
        icon:
            Icon(_dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      );

  @override
  Widget build(BuildContext context) => Theme(
      data: _theme,
      child: LayoutBuilder(builder: (context, size) {
        final wide = size.maxWidth >= 920;
        return Scaffold(
          backgroundColor: _background,
          appBar: wide
              ? null
              : AppBar(
                  backgroundColor: _panel,
                  title: Text(_sections[_section]!),
                  actions: [_tools()],
                ),
          drawer: wide ? null : Drawer(child: _menu(drawer: true)),
          body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (wide) SizedBox(width: 244, child: _menu(drawer: false)),
            if (wide) VerticalDivider(width: 1, color: _border),
            Expanded(
                child: SafeArea(
              child: SingleChildScrollView(
                key: ValueKey(_section),
                padding: EdgeInsets.fromLTRB(
                    wide ? 32 : 16, wide ? 28 : 19, wide ? 32 : 16, 32),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      if (wide)
                                        Text(_sections[_section]!,
                                            style: const TextStyle(
                                                fontSize: 30,
                                                height: 1.15,
                                                fontWeight: FontWeight.w800)),
                                      if (wide) const SizedBox(height: 8),
                                      Text(_descriptions[_section]!,
                                          style: TextStyle(color: _muted)),
                                    ])),
                                if (wide) _tools(),
                              ]),
                          const SizedBox(height: 22),
                          if (_section == 'management')
                            widget.management
                          else
                            FutureBuilder<Map<String, dynamic>>(
                              key: ValueKey(_section),
                              future: _future,
                              builder: (context, snapshot) => Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_section != 'overview')
                                    _AdminPanel(child: _filters(snapshot.data)),
                                  if (_section != 'overview')
                                    const SizedBox(height: 14),
                                  if (snapshot.connectionState ==
                                      ConnectionState.waiting)
                                    const LinearProgressIndicator()
                                  else if (snapshot.hasError)
                                    _AdminPanel(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(
                                              'Không tải được dữ liệu. ${snapshot.error}'),
                                          const SizedBox(height: 8),
                                          OutlinedButton(
                                              onPressed: () => setState(
                                                  () => _future = _fetch()),
                                              child: const Text('Thử lại')),
                                        ]))
                                  else if (snapshot.hasData)
                                    if (_section == 'overview')
                                      _overview(snapshot.data!)
                                    else
                                      _records(snapshot.data!),
                                ],
                              ),
                            ),
                        ]),
                  ),
                ),
              ),
            )),
          ]),
        );
      }));

  Widget _period() => Align(
        alignment: Alignment.centerLeft,
        child: DropdownButton<int>(
          value: _days,
          items: [
            for (final days in [7, 30, 90])
              DropdownMenuItem(value: days, child: Text('$days ngày gần nhất'))
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _days = value;
              _future = _fetch();
            });
          },
        ),
      );

  void _submitSearch() {
    _query = _search.text.trim();
    _goPage(1);
  }

  Widget _filters(Map<String, dynamic>? data) {
    final statuses = <String>{
      ...(data?['statuses'] as List? ?? []).whereType<String>(),
      if (_status.isNotEmpty) _status,
    };
    return Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
              width: 240,
              child: TextField(
                controller: _search,
                onSubmitted: (_) => _submitSearch(),
                decoration: const InputDecoration(
                    labelText: 'Tìm kiếm', prefixIcon: Icon(Icons.search)),
              )),
          FilledButton(onPressed: _submitSearch, child: const Text('Tìm')),
          DropdownButton<String>(
            value: _status,
            items: [
              DropdownMenuItem(
                  value: '',
                  child: Text(_section == 'reviews'
                      ? 'Tất cả điểm'
                      : 'Tất cả trạng thái')),
              for (final value in statuses)
                DropdownMenuItem(value: value, child: Text(_format(value))),
            ],
            onChanged: (value) {
              if (value == null) return;
              _status = value;
              _goPage(1);
            },
          ),
        ]);
  }

  List<Map<String, dynamic>> _periodSeries(
      Map<String, dynamic> data, String key) {
    final rows = _rows(data[key]);
    final end = DateTime.tryParse('${data['end']}');
    final days = data['days'];
    if (rows.isEmpty || end == null || days is! int) return rows;
    final totals = {
      for (final row in rows) row['day']: num.tryParse('${row['total']}') ?? 0,
    };
    final first = end.subtract(Duration(days: days - 1));
    final step = days == 90
        ? 7
        : days == 30
            ? 2
            : 1;
    String dayKey(int offset) =>
        first.add(Duration(days: offset)).toIso8601String().substring(0, 10);
    return [
      for (var offset = 0; offset < days; offset += step)
        {
          'day': dayKey(offset),
          'through': dayKey((offset + step - 1).clamp(offset, days - 1)),
          'total': [
            for (var index = offset;
                index < offset + step && index < days;
                index++)
              totals[dayKey(index)] ?? 0,
          ].fold<num>(0, (sum, value) => sum + value),
        },
    ];
  }

  Widget _overview(Map<String, dynamic> data) {
    final totals = data['totals'] as Map<String, dynamic>;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _responsiveCards([
        _metric(Icons.inventory_2_outlined, 'Tổng đơn hàng',
            _format(totals['orders']),
            action: () => _select('orders')),
        _metric(
            Icons.people_outline, 'Tổng tài khoản', _format(totals['users']),
            action: () => _select('users')),
        _metric(Icons.delivery_dining, 'Tài xế sẵn sàng',
            _format(totals['availableDrivers']),
            color: (_dark ? const Color(0xFF72E6B5) : const Color(0xFF0A7955))),
        _metric(Icons.pending_actions_outlined, 'Hồ sơ chờ duyệt',
            _format(totals['applications']),
            color: const Color(0xFFF8C380),
            action: () => _select('management')),
      ], maxColumns: 4, minimum: 185),
      const SizedBox(height: 24),
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Hoạt động theo thời gian',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            _period(),
          ]),
      const SizedBox(height: 12),
      _responsiveCards([
        _metric(Icons.local_shipping_outlined, 'Cước của đơn đã giao',
            _format(totals['deliveredFees'], 'amount')),
        _metric(Icons.receipt_long_outlined, 'Thanh toán đơn thành công',
            _format(totals['completedPayments'], 'amount'),
            color: (_dark ? const Color(0xFF72E6B5) : const Color(0xFF0A7955))),
      ], maxColumns: 2, minimum: 265),
      const SizedBox(height: 14),
      _AdminPanel(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              const Text('Xu hướng trong kỳ',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              Wrap(spacing: 6, children: [
                for (final entry in const {
                  'orderDays': 'Đơn hàng',
                  'userDays': 'Tài khoản mới',
                  'paymentDays': 'Thanh toán',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _chartSeries == entry.key,
                    onSelected: (_) => setState(() => _chartSeries = entry.key),
                  ),
              ]),
            ],
          ),
          const SizedBox(height: 16),
          _TimeChart(
            key: ValueKey(_chartSeries),
            days: data['days'] as int,
            rows: _periodSeries(data, _chartSeries),
            money: _chartSeries == 'paymentDays',
          ),
        ]),
      ),
      const SizedBox(height: 14),
      _responsiveCards([
        _Chart('Trạng thái đơn trong kỳ', _rows(data['ordersByStatus'])),
        _Chart('Tài khoản theo vai trò', _rows(data['roles'])),
      ], maxColumns: 2, minimum: 340),
      const SizedBox(height: 20),
      _AdminPanel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(
              child: Text('Đơn hàng mới nhất',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          TextButton(
              onPressed: () => _select('orders'),
              child: const Text('Xem tất cả')),
        ]),
        _list('orders', _rows(data['recent'])),
      ])),
      const SizedBox(height: 16),
      _AdminPanel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Vận hành và đối soát',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        _responsiveCards([
          for (final entry in _metrics.entries)
            if (!const {'orders', 'users', 'availableDrivers', 'applications'}
                .contains(entry.key))
              Row(children: [
                Expanded(
                    child: Text(entry.value, style: TextStyle(color: _muted))),
                const SizedBox(width: 8),
                Text(_format(totals[entry.key]),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
        ], maxColumns: 3, minimum: 220),
      ])),
    ]);
  }

  Widget _metric(IconData icon, String caption, String value,
      {Color? color, VoidCallback? action}) {
    return _AdminPanel(
      onTap: action,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _AdminIcon(icon, color: color),
          const Spacer(),
          if (action != null)
            Icon(Icons.arrow_outward, size: 17, color: _muted),
        ]),
        const SizedBox(height: 12),
        Text(value,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(caption, style: TextStyle(color: _muted, fontSize: 13)),
      ]),
    );
  }

  Widget _records(Map<String, dynamic> data) {
    final total = data['total'] as int;
    final pages = (total / (data['size'] as int)).ceil().clamp(1, total + 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _AdminPanel(child: _list(_section, _rows(data['records']))),
      Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('$total bản ghi · Trang $_page/$pages'),
            IconButton(
                tooltip: 'Trang trước',
                onPressed: _page > 1 ? () => _goPage(_page - 1) : null,
                icon: const Icon(Icons.chevron_left)),
            IconButton(
                tooltip: 'Trang sau',
                onPressed: _page < pages ? () => _goPage(_page + 1) : null,
                icon: const Icon(Icons.chevron_right)),
          ]),
    ]);
  }

  void _goPage(int page) => setState(() {
        _page = page;
        _future = _fetch();
      });

  Widget _list(String dataset, List<Map<String, dynamic>> records) {
    if (records.isEmpty) {
      return const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Không có bản ghi phù hợp.'));
    }
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= 670) return _table(dataset, records);
      return _compactList(dataset, records);
    });
  }

  Widget _table(String dataset, List<Map<String, dynamic>> records) {
    final columns = _tableColumns[dataset]!;
    return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: DataTable(
                  columnSpacing: 20,
                  horizontalMargin: 12,
                  headingRowHeight: 44,
                  dataRowMinHeight: 44,
                  dataRowMaxHeight: 52,
                  headingRowColor:
                      WidgetStatePropertyAll(_scheme.secondaryContainer),
                  headingTextStyle: TextStyle(
                      color: _scheme.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 14),
                  dataRowColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.hovered)
                          ? _scheme.secondaryContainer.withValues(alpha: .5)
                          : null),
                  columns: [
                    for (final key in columns)
                      DataColumn(label: Text(_fields[key]!)),
                    const DataColumn(label: Text('Chi tiết')),
                  ],
                  rows: [
                    for (final record in records)
                      DataRow(cells: [
                        for (final key in columns)
                          DataCell(ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: Text(_format(record[key], key),
                                overflow: TextOverflow.ellipsis),
                          )),
                        DataCell(IconButton(
                          tooltip: 'Xem chi tiết',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _detail(dataset, record),
                        )),
                      ]),
                  ],
                ),
              ),
            ));
  }

  Widget _compactList(String dataset, List<Map<String, dynamic>> records) {
    return Column(children: [
      for (final row in records)
        Card(
            child: ListTile(
          title: Text(
              '${row['code'] ?? row['reference'] ?? row['fullName'] ?? '#${row['id']}'}'),
          subtitle: Text([
            if (row['customer'] != null) _format(row['customer']),
            if (row['fullName'] != null && row['reference'] != null)
              _format(row['fullName']),
            if (row['status'] != null) _format(row['status']),
            if (row['rating'] != null) '${row['rating']}/5',
            if (row['amount'] != null) _format(row['amount'], 'amount'),
            if (row['fee'] != null) _format(row['fee'], 'fee'),
            if (row['email'] != null) _format(row['email']),
          ].join(' · ')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _detail(dataset, row),
        )),
    ]);
  }

  void _detail(String dataset, Map<String, dynamic> row) {
    final future = dataset == 'orders' || dataset == 'users'
        ? _auth.adminRecordDetail(dataset, row['id'] as Object)
        : Future.value(<String, dynamic>{});
    showDialog<void>(
        context: context,
        builder: (context) => Theme(
            data: _theme,
            child: AlertDialog(
              title: const Text('Chi tiết bản ghi'),
              content: SizedBox(
                  width: 560,
                  child: FutureBuilder<Map<String, dynamic>>(
                    future: future,
                    builder: (context, snapshot) {
                      final data = snapshot.data ?? {};
                      final extra = data['order'] ?? data['user'];
                      return SingleChildScrollView(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                            if (snapshot.connectionState ==
                                ConnectionState.waiting)
                              const LinearProgressIndicator(),
                            if (snapshot.hasError)
                              Text(
                                  'Không tải được chi tiết. ${snapshot.error}'),
                            _RecordFields({
                              ...row,
                              if (extra is Map<String, dynamic>) ...extra
                            }),
                            for (final group in {
                              'history': 'Lịch sử đơn hàng',
                              'items': 'Mặt hàng',
                              'addresses': 'Địa chỉ',
                              'statusHistory': 'Lịch sử tài khoản'
                            }.entries)
                              if (_rows(data[group.key]).isNotEmpty) ...[
                                const Divider(),
                                Text(group.value,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                for (final item in _rows(data[group.key]))
                                  Card(
                                      child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: _RecordFields(item))),
                              ],
                          ]));
                    },
                  )),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Đóng'))
              ],
            )));
  }
}

class _RecordFields extends StatelessWidget {
  const _RecordFields(this.data);
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final item in data.entries)
          if (_fields.containsKey(item.key) &&
              item.value != null &&
              item.value != '')
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                    '${_fields[item.key]}: ${_format(item.value, item.key)}')),
      ]);
}

Widget _responsiveCards(List<Widget> children,
        {required int maxColumns, required double minimum}) =>
    LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final columns = ((constraints.maxWidth + gap) / (minimum + gap))
          .floor()
          .clamp(1, maxColumns);
      final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final child in children) SizedBox(width: width, child: child),
      ]);
    });

class _AdminPanel extends StatelessWidget {
  const _AdminPanel({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class _AdminIcon extends StatelessWidget {
  const _AdminIcon(this.icon, {this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 39,
      height: 39,
      decoration: BoxDecoration(
          color: accent.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, size: 21, color: accent),
    );
  }
}

class _TimeChart extends StatefulWidget {
  const _TimeChart(
      {super.key, required this.rows, required this.days, required this.money});
  final List<Map<String, dynamic>> rows;
  final int days;
  final bool money;

  @override
  State<_TimeChart> createState() => _TimeChartState();
}

class _TimeChartState extends State<_TimeChart> {
  int? _selected;

  double _value(Map<String, dynamic> row) =>
      double.tryParse('${row['total']}') ?? 0;

  String _number(double value) =>
      _format(value.round(), widget.money ? 'amount' : '');

  String _date(Object? value) {
    final date = DateTime.tryParse('$value');
    return date == null ? '—' : '${date.day}/${date.month}';
  }

  String _range(Map<String, dynamic> row) {
    final first = _date(row['day']);
    final last = _date(row['through']);
    return row['through'] == null || first == last ? first : '$first – $last';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = widget.rows;
    if (rows.isEmpty) {
      return const SizedBox(
          height: 160, child: Center(child: Text('Chưa có dữ liệu trong kỳ.')));
    }
    final selected = _selected?.clamp(0, rows.length - 1);
    final selection = selected == null ? null : rows[selected];
    final summary = rows.fold<double>(0, (sum, row) => sum + _value(row));
    final max = rows.fold<double>(
        0, (peak, row) => _value(row) > peak ? _value(row) : peak);
    final step = (max / 4).ceil().clamp(1, double.infinity);
    final ceiling = step * 4;
    final grouped = widget.days == 90
        ? 'nhóm 7 ngày'
        : widget.days == 30
            ? 'nhóm 2 ngày'
            : 'ngày';
    final unit = widget.money ? 'Số tiền (₫)' : 'Số lượng';
    final compactMoney = widget.money && ceiling >= 1000000;
    const height = 186.0;
    final labelStyle = TextStyle(
        color: scheme.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w500);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text('$unit theo $grouped', style: labelStyle),
            Text(
                selection == null
                    ? 'Tổng trong kỳ: ${_number(summary)}'
                    : '${_range(selection)}: ${_number(_value(selection))}',
                style: TextStyle(
                    color: scheme.onSurface, fontWeight: FontWeight.w700)),
          ]),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: height + 14,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var tick = 4; tick >= 0; tick--)
                  Text(
                    compactMoney
                        ? '${(step * tick / 1000000).toStringAsFixed(1)} tr'
                        : _number((step * tick).toDouble()),
                    style: labelStyle,
                  ),
              ]),
        ),
        const SizedBox(width: 9),
        Expanded(child: LayoutBuilder(builder: (context, size) {
          final labelSlots = (size.maxWidth / 55).floor().clamp(2, 8);
          final interval = ((rows.length - 1) / (labelSlots - 1))
              .ceil()
              .clamp(1, rows.length);
          return Stack(children: [
            Positioned(
                left: 0,
                right: 0,
                top: 7,
                height: height + 1,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(5,
                      (_) => Divider(height: 1, color: scheme.outlineVariant)),
                )),
            Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(children: [
                  for (var index = 0; index < rows.length; index++)
                    Expanded(
                        child: Column(children: [
                      Tooltip(
                        message:
                            '${_range(rows[index])}: ${_number(_value(rows[index]))}',
                        child: Semantics(
                          label:
                              '${_range(rows[index])}: ${_number(_value(rows[index]))}',
                          button: true,
                          selected: selected == index,
                          child: InkWell(
                            onTap: () => setState(() =>
                                _selected = selected == index ? null : index),
                            child: SizedBox(
                                height: height,
                                width: double.infinity,
                                child: Center(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      widthFactor: .72,
                                      child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 46),
                                        child: Container(
                                          height: (_value(rows[index]) /
                                                  ceiling *
                                                  height)
                                              .clamp(2, height),
                                          decoration: BoxDecoration(
                                            color: _value(rows[index]) == 0
                                                ? scheme.outlineVariant
                                                : scheme.primary.withValues(
                                                    alpha: selected == null ||
                                                            selected == index
                                                        ? 1
                                                        : .48),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                    top: Radius.circular(4)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )),
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),
                      SizedBox(
                          height: 17,
                          child: OverflowBox(
                            minWidth: 0,
                            maxWidth: 52,
                            child: index % interval == 0
                                ? Text(_date(rows[index]['day']),
                                    style: labelStyle, maxLines: 1)
                                : null,
                          )),
                    ])),
                ])),
          ]);
        })),
      ]),
      const SizedBox(height: 12),
      ExpansionTile(
        dense: true,
        tilePadding: EdgeInsets.zero,
        title: const Text('Xem số liệu chi tiết'),
        children: [
          for (final row in rows)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(child: Text(_range(row), style: labelStyle)),
                  Text(_number(_value(row)),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ])),
        ],
      ),
    ]);
  }
}

class _Chart extends StatelessWidget {
  const _Chart(this.title, this.rows);
  final String title;
  final List<Map<String, dynamic>> rows;

  double _value(Map<String, dynamic> row) =>
      double.tryParse('${row['total']}') ?? 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sorted = [...rows]..sort((a, b) => _value(b).compareTo(_value(a)));
    final total = sorted.fold<double>(0, (sum, row) => sum + _value(row));
    return _AdminPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        if (total == 0)
          const Text('Chưa có dữ liệu trong kỳ.')
        else
          for (final row in sorted)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text(_format(row['label']),
                            style: TextStyle(color: scheme.onSurface))),
                    Text(
                        '${_value(row).round()}  ·  ${(_value(row) * 100 / total).round()}%',
                        style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: scheme.primary,
                    backgroundColor: scheme.secondaryContainer,
                    value: _value(row) / total,
                  ),
                ])),
      ]),
    );
  }
}
