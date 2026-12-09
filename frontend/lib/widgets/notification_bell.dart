import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class NotificationBellButton extends StatefulWidget {
  const NotificationBellButton({super.key});

  @override
  State<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  final _auth = AuthService();
  int _unreadCount = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchCount();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _fetchCount(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchCount() async {
    try {
      final res = await _auth.getNotifications();
      if (!mounted) return;
      final count = (res['unreadCount'] as num?)?.toInt() ?? 0;
      if (count != _unreadCount) {
        setState(() => _unreadCount = count);
      }
    } catch (_) {
      // Ignore transient poll errors
    }
  }

  Future<void> _openNotificationsPage() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
    if (mounted) _fetchCount();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Thông báo',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _openNotificationsPage,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration:
                  AppDeco.iconBox(AppColors.surfaceElevated, radius: 10),
              child: Icon(
                _unreadCount > 0
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: _unreadCount > 0
                    ? AppColors.accent
                    : AppColors.textSecondary,
                size: 18,
              ),
            ),
            if (_unreadCount > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.surfaceCard,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    _unreadCount > 9 ? '9+' : '$_unreadCount',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _auth = AuthService();
  bool _loading = true;
  String? _error;
  String _typeFilter = 'all';
  String _dateFilter = 'all'; // all, today, 7d, 30d, custom
  DateTime? _customDate;
  int _visibleCount = 8;
  List<Map<String, dynamic>> _items = const [];
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _auth.getNotifications();
      if (!mounted) return;
      final raw = (res['notifications'] as List<dynamic>?) ?? const [];
      setState(() {
        _items = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
        _error = null;
      });
    } on AuthException catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _error = 'Không tải được thông báo.';
        _loading = false;
      });
    }
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['isRead'] == true) return;
    final id = (item['id'] as num?)?.toInt();
    if (id == null) return;
    setState(() => item['isRead'] = true);
    try {
      await _auth.markNotificationRead(id);
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    setState(() {
      for (final item in _items) {
        item['isRead'] = true;
      }
    });
    try {
      await _auth.markAllNotificationsRead();
    } catch (_) {}
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      helpText: 'Chọn ngày cần lọc thông báo',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      setState(() {
        _customDate = picked;
        _dateFilter = 'custom';
      });
    }
  }

  (IconData, Color) _typeMeta(String type) => switch (type) {
        'wallet' => (Icons.account_balance_wallet_rounded, AppColors.gold),
        'success' => (Icons.check_circle_rounded, AppColors.success),
        'warning' => (Icons.report_problem_rounded, AppColors.error),
        'order' => (Icons.local_shipping_rounded, AppColors.accent),
        _ => (Icons.notifications_rounded, AppColors.info),
      };

  String _fmtDateShort(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  String _fmtTime(dynamic raw) {
    final dt = DateTime.tryParse((raw ?? '').toString())?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)} · ${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  bool _matchesType(Map<String, dynamic> item) {
    final type = (item['type'] ?? 'info').toString().toLowerCase();
    final title = (item['title'] ?? '').toString().toLowerCase();
    final hasOrder = item['orderId'] != null;
    final isWalletLike = type == 'wallet' ||
        title.contains('ví') ||
        title.contains('nạp') ||
        title.contains('rút') ||
        title.contains('hoàn tiền') ||
        title.contains('cộng') ||
        title.contains('trừ');
    return switch (_typeFilter) {
      'unread' => item['isRead'] != true,
      'order' =>
        type == 'order' || (hasOrder && !isWalletLike && type != 'warning'),
      'wallet' => isWalletLike,
      'warning' => type == 'warning',
      _ => true,
    };
  }

  bool _matchesDate(Map<String, dynamic> item) {
    if (_dateFilter == 'all') return true;
    final dt = DateTime.tryParse((item['createdAt'] ?? '').toString())?.toLocal();
    if (dt == null) return false;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return switch (_dateFilter) {
      'today' => !dt.isBefore(todayStart),
      '7d' => !dt.isBefore(todayStart.subtract(const Duration(days: 6))),
      '30d' => !dt.isBefore(todayStart.subtract(const Duration(days: 29))),
      'custom' => _customDate != null &&
          dt.year == _customDate!.year &&
          dt.month == _customDate!.month &&
          dt.day == _customDate!.day,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((e) => e['isRead'] != true).length;
    final filtered =
        _items.where((e) => _matchesType(e) && _matchesDate(e)).toList();

    const typeFilters = <(String, String)>[
      ('all', 'Tất cả'),
      ('unread', 'Chưa đọc'),
      ('order', 'Đơn hàng'),
      ('wallet', 'Ví tiền'),
      ('warning', 'Cảnh báo'),
    ];
    const dateFilters = <(String, String)>[
      ('all', 'Mọi ngày'),
      ('today', 'Hôm nay'),
      ('7d', '7 ngày'),
      ('30d', '30 ngày'),
    ];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Header ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.card(radius: 12),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: AppColors.textSecondary,
                              size: 17,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Thông báo',
                                style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                unread > 0
                                    ? 'Bạn có $unread thông báo chưa đọc'
                                    : 'Tất cả thông báo đã được đọc',
                                style: GoogleFonts.inter(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unread > 0)
                          TextButton.icon(
                            onPressed: _markAllRead,
                            icon: const Icon(Icons.done_all_rounded, size: 17),
                            label: const Text('Đọc tất cả'),
                          ),
                      ],
                    ),
                  ),

                  // ── Type Filter Chips ──
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: typeFilters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final (key, label) = typeFilters[idx];
                        final selected = _typeFilter == key;
                        return ChoiceChip(
                          label: Text(
                            key == 'unread' && unread > 0
                                ? '$label ($unread)'
                                : label,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: AppColors.accent,
                          backgroundColor: AppColors.surfaceCard,
                          side: BorderSide(
                            color: selected
                                ? AppColors.accent
                                : AppColors.textMuted.withValues(alpha: .22),
                          ),
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() {
                            _typeFilter = key;
                            _visibleCount = 8;
                          }),
                        );
                      },
                    ),
                  ),

                  // ── Date Filter Row ──
                  SizedBox(
                    height: 42,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      children: [
                        for (final (key, label) in dateFilters) ...[
                          ChoiceChip(
                            label: Text(
                              label,
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: _dateFilter == key
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _dateFilter == key
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                              ),
                            ),
                            selected: _dateFilter == key,
                            showCheckmark: false,
                            selectedColor:
                                AppColors.accent.withValues(alpha: .15),
                            backgroundColor: AppColors.surfaceCard,
                            side: BorderSide(
                              color: _dateFilter == key
                                  ? AppColors.accent
                                  : AppColors.textMuted.withValues(alpha: .2),
                            ),
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() {
                              _dateFilter = key;
                              _visibleCount = 8;
                            }),
                          ),
                          const SizedBox(width: 8),
                        ],
                        ActionChip(
                          avatar: Icon(
                            Icons.calendar_month_rounded,
                            size: 16,
                            color: _dateFilter == 'custom'
                                ? AppColors.accent
                                : AppColors.textSecondary,
                          ),
                          label: Text(
                            _dateFilter == 'custom' && _customDate != null
                                ? _fmtDateShort(_customDate!)
                                : 'Chọn ngày',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: _dateFilter == 'custom'
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _dateFilter == 'custom'
                                  ? AppColors.accent
                                  : AppColors.textSecondary,
                            ),
                          ),
                          backgroundColor: _dateFilter == 'custom'
                              ? AppColors.accent.withValues(alpha: .15)
                              : AppColors.surfaceCard,
                          side: BorderSide(
                            color: _dateFilter == 'custom'
                                ? AppColors.accent
                                : AppColors.textMuted.withValues(alpha: .2),
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: _pickCustomDate,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 6),
                  Divider(
                    height: 1,
                    color: AppColors.textMuted.withValues(alpha: .16),
                  ),

                  // ── Notification List ──
                  Expanded(
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          )
                        : _error != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    _error!,
                                    style: GoogleFonts.inter(
                                      color: AppColors.error,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              )
                            : filtered.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(32),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.notifications_off_outlined,
                                            size: 46,
                                            color: AppColors.textMuted,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            _typeFilter == 'all' &&
                                                    _dateFilter == 'all'
                                                ? 'Chưa có thông báo nào.'
                                                : 'Không có thông báo phù hợp bộ lọc.',
                                            style: GoogleFonts.inter(
                                              color: AppColors.textSecondary,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : Builder(builder: (_) {
                                    final shown =
                                        filtered.take(_visibleCount).toList();
                                    final remaining =
                                        filtered.length - shown.length;
                                    final hasFooter =
                                        remaining > 0 || _visibleCount > 8;
                                    return ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 12, 16, 28),
                                      itemCount:
                                          shown.length + (hasFooter ? 1 : 0),
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (_, i) {
                                        if (hasFooter && i == shown.length) {
                                          return Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (remaining > 0)
                                                OutlinedButton.icon(
                                                  onPressed: () => setState(() =>
                                                      _visibleCount += 8),
                                                  icon: const Icon(
                                                      Icons.expand_more_rounded,
                                                      size: 18),
                                                  label: Text(
                                                      'Xem thêm (còn $remaining)'),
                                                ),
                                              if (remaining > 0 &&
                                                  _visibleCount > 8)
                                                const SizedBox(width: 8),
                                              if (_visibleCount > 8)
                                                TextButton.icon(
                                                  onPressed: () => setState(
                                                      () => _visibleCount = 8),
                                                  icon: const Icon(
                                                      Icons.expand_less_rounded,
                                                      size: 18),
                                                  label: const Text('Thu gọn'),
                                                ),
                                            ],
                                          );
                                        }
                                        final item = shown[i];
                                      final isRead = item['isRead'] == true;
                                      final (icon, color) = _typeMeta(
                                          (item['type'] ?? 'info').toString());
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => _markRead(item),
                                        child: Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: isRead
                                                ? AppColors.surfaceCard
                                                : color.withValues(alpha: .08),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: isRead
                                                  ? AppColors.textMuted
                                                      .withValues(alpha: .16)
                                                  : color.withValues(
                                                      alpha: .38),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: AppDeco.iconBox(
                                                  color.withValues(alpha: .16),
                                                  radius: 12,
                                                ),
                                                child: Icon(icon,
                                                    color: color, size: 20),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            (item['title'] ??
                                                                    '')
                                                                .toString(),
                                                            style: GoogleFonts
                                                                .inter(
                                                              color: AppColors
                                                                  .textPrimary,
                                                              fontSize: 14,
                                                              fontWeight: isRead
                                                                  ? FontWeight
                                                                      .w600
                                                                  : FontWeight
                                                                      .w800,
                                                            ),
                                                          ),
                                                        ),
                                                        if (!isRead)
                                                          Container(
                                                            width: 9,
                                                            height: 9,
                                                            margin:
                                                                const EdgeInsets
                                                                    .only(
                                                                    left: 8),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: color,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      (item['body'] ?? '')
                                                          .toString(),
                                                      style: GoogleFonts.inter(
                                                        color: AppColors
                                                            .textSecondary,
                                                        fontSize: 13,
                                                        height: 1.4,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      _fmtTime(
                                                          item['createdAt']),
                                                      style: GoogleFonts.inter(
                                                        color:
                                                            AppColors.textMuted,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                  }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
