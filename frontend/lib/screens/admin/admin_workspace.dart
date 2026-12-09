import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../widgets/support_chat.dart';
import 'admin_authenticator_settings.dart';
import 'admin_withdrawals_view.dart';

part 'admin_display_data.dart';
part 'widgets/admin_components.dart';
part 'widgets/admin_charts.dart';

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
      if (section != 'management' && section != 'security' && section != 'support' && section != 'payments') _future = _fetch();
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
                          if (_section == 'security')
                            const AdminAuthenticatorSettings()
                          else if (_section == 'support')
                            const AdminSupportInboxView()
                          else if (_section == 'payments')
                            const AdminWithdrawalsView()
                          else if (_section == 'management')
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
