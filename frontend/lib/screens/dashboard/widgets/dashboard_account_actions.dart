part of '../dashboard_screen.dart';

// ─── Account Actions ──────────────────────────────────────────────────────────
class _AccountActions extends StatefulWidget {
  const _AccountActions({required this.role});
  final String role;
  @override
  State<_AccountActions> createState() => _AccountActionsState();
}

class _AccountActionsState extends State<_AccountActions> {
  final _auth = AuthService();
  bool _busy = false;

  Future<void> _form(String title, List<String> labels,
      Future<void> Function(List<String>) submit) async {
    final controllers =
        List.generate(labels.length, (_) => TextEditingController());
    final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: Text(title,
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                      labels.length,
                      (i) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: TextField(
                              controller: controllers[i],
                              style: GoogleFonts.inter(
                                  color: AppColors.textPrimary, fontSize: 13),
                              decoration: InputDecoration(labelText: labels[i]),
                            ),
                          ))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: Text('Hủy',
                        style: GoogleFonts.inter(
                            color: AppColors.textSecondary))),
                GlowButton(
                  label: 'Gửi',
                  onPressed: () async {
                    if (controllers.any((c) => c.text.trim().isEmpty)) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Vui lòng nhập đủ thông tin.')));
                      return;
                    }
                    try {
                      await submit(controllers.map((c) => c.text.trim()).toList());
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } on AuthException catch (e) {
                      if (dialogContext.mounted)
                        ScaffoldMessenger.of(dialogContext)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                    }
                  },
                  width: 90,
                  height: 40,
                ),
              ],
            ));
    for (final c in controllers) { c.dispose(); }
    if (result == true && mounted)
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu.')));
  }

  Future<void> _reviewQueue() async {
    setState(() => _busy = true);
    try {
      final applications = await _auth.pendingDriverApplications();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
                title: Text('Hồ sơ tài xế chờ duyệt',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 520,
                    child: applications.isEmpty
                        ? Text('Không có hồ sơ tài xế chờ duyệt.')
                        : ListView(
                            shrinkWrap: true,
                            children: applications
                                .where((e) => e['status'] == 'pending')
                                .map((raw) {
                              final row = raw as Map<String, dynamic>;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ListTile(
                                  title: Text(row['fullName'] as String? ?? 'Tài xế',
                                      style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                                  subtitle: Text('${row['email']} · ${row['vehiclePlate']}',
                                      style: GoogleFonts.inter(fontSize: 12)),
                                  trailing: Wrap(spacing: 4, children: [
                                    IconButton(
                                        tooltip: 'Duyệt',
                                        icon: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                                        onPressed: () async {
                                          await _auth.reviewDriverApplication(row['id'] as int, 'approved', '');
                                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                                        }),
                                    IconButton(
                                        tooltip: 'Từ chối',
                                        icon: const Icon(Icons.cancel, color: AppColors.error),
                                        onPressed: () async {
                                          await _auth.reviewDriverApplication(row['id'] as int, 'rejected', 'Không đạt yêu cầu duyệt.');
                                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                                        }),
                                  ]),
                                ),
                              );
                            }).toList())),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _manageWithdrawals() async {
    setState(() => _busy = true);
    try {
      final withdrawals = await _auth.adminWithdrawals();
      if (!mounted) return;
      String fmt(double n) {
        final s = n.toStringAsFixed(0);
        return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Yêu cầu rút tiền tài xế',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 560,
            child: withdrawals.isEmpty
                ? const Text('Chưa có yêu cầu rút tiền nào.')
                : ListView(
                    shrinkWrap: true,
                    children: withdrawals.map((raw) {
                      final row = raw as Map<String, dynamic>;
                      final status = (row['status'] ?? 'pending').toString();
                      final amount =
                          (row['amount'] as num?)?.toDouble() ?? 0.0;
                      final statusText = switch (status) {
                        'approved' => 'Đã duyệt',
                        'rejected' => 'Từ chối',
                        _ => 'Chờ duyệt',
                      };
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          title: Text(
                            '${row['driverName'] ?? 'Tài xế'} · ${fmt(amount)}',
                            style:
                                GoogleFonts.inter(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${row['bankName']} · ${row['accountNumber']} · ${row['accountHolder']}\nTrạng thái: $statusText${row['adminNote'] != null && row['adminNote'].toString().isNotEmpty ? ' · ${row['adminNote']}' : ''}',
                            style: GoogleFonts.inter(fontSize: 12),
                          ),
                          isThreeLine: true,
                          trailing: status == 'pending'
                              ? Wrap(spacing: 4, children: [
                                  IconButton(
                                    tooltip: 'Duyệt rút tiền',
                                    icon: Icon(Icons.check_circle,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary),
                                    onPressed: () async {
                                      try {
                                        await _auth.reviewAdminWithdrawal(
                                          (row['id'] as num).toInt(),
                                          'approved',
                                          'Đã duyệt chuyển khoản',
                                        );
                                        if (dialogContext.mounted) {
                                          Navigator.pop(dialogContext);
                                        }
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(const SnackBar(
                                                  content: Text(
                                                      'Đã duyệt yêu cầu rút tiền.')));
                                        }
                                      } on AuthException catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(e.message)));
                                        }
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Từ chối',
                                    icon: const Icon(Icons.cancel,
                                        color: AppColors.error),
                                    onPressed: () async {
                                      final reason = await _askReason(
                                          'Lý do từ chối yêu cầu rút tiền');
                                      if (reason == null) return;
                                      try {
                                        await _auth.reviewAdminWithdrawal(
                                          (row['id'] as num).toInt(),
                                          'rejected',
                                          reason,
                                        );
                                        if (dialogContext.mounted) {
                                          Navigator.pop(dialogContext);
                                        }
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(const SnackBar(
                                                  content: Text(
                                                      'Đã từ chối và hoàn tiền về ví tài xế.')));
                                        }
                                      } on AuthException catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(e.message)));
                                        }
                                      }
                                    },
                                  ),
                                ])
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askReason(String title) => showDialog<String>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
            title: Text(title, style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            content: TextField(
                controller: controller,
                maxLength: 500,
                maxLines: 3,
                style: GoogleFonts.inter(fontSize: 13),
                decoration: const InputDecoration(labelText: 'Lý do')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Hủy')),
              GlowButton(
                label: 'Xác nhận',
                onPressed: () {
                  if (controller.text.trim().length < 3) {
                    ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Lý do cần ít nhất 3 ký tự.')));
                    return;
                  }
                  Navigator.pop(ctx, controller.text.trim());
                },
                width: 110,
                height: 40,
              ),
            ]);
      });

  Future<void> _manageAccounts() async {
    try {
      final users = await _auth.adminUsers();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: Text('Quản lý tài khoản',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 550,
                    height: 470,
                    child: ListView(
                        children: users.map((raw) {
                      final user = raw as Map<String, dynamic>;
                      final active = user['status'] == 'active';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                        child: ListTile(
                          title: Text(user['fullName'] as String? ?? '',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                          subtitle: Text('${user['email']} · ${user['role']}',
                              style: GoogleFonts.inter(fontSize: 12)),
                          trailing: Switch(
                              value: active,
                              activeThumbColor: Theme.of(ctx).colorScheme.primary,
                              onChanged: (value) async {
                                final reason = await _askReason(value ? 'Lý do kích hoạt' : 'Lý do tạm khóa');
                                if (reason == null || !ctx.mounted) return;
                                try {
                                  await _auth.setAccountStatus((user['id'] as num).toInt(), value ? 'active' : 'disabled', reason);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                } on AuthException catch (e) {
                                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                                }
                              }),
                        ),
                      );
                    }).toList())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _manageVehicles() async {
    try {
      final vehicles = await _auth.adminVehicles();
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: Text('Duyệt phương tiện', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 550,
                    height: 460,
                    child: vehicles.isEmpty
                        ? Center(child: Text('Chưa có phương tiện.'))
                        : ListView(children: vehicles.map((raw) {
                            final v = raw as Map<String, dynamic>;
                            final pending = v['reviewStatus'] == 'pending';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              child: ListTile(
                                title: Text('${v['plateNumber']} · ${v['vehicleType']}',
                                    style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                                subtitle: Text('${v['driverName']} · ${v['reviewStatus']}',
                                    style: GoogleFonts.inter(fontSize: 12)),
                                trailing: pending
                                    ? Wrap(spacing: 4, children: [
                                        IconButton(
                                            tooltip: 'Duyệt',
                                            icon: Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                                            onPressed: () async {
                                              await _auth.reviewVehicle((v['id'] as num).toInt(), 'approved', '');
                                              if (ctx.mounted) Navigator.pop(ctx);
                                            }),
                                        IconButton(
                                            tooltip: 'Từ chối',
                                            icon: const Icon(Icons.cancel, color: AppColors.error),
                                            onPressed: () async {
                                              final reason = await _askReason('Lý do từ chối');
                                              if (reason == null) return;
                                              await _auth.reviewVehicle((v['id'] as num).toInt(), 'rejected', reason);
                                              if (ctx.mounted) Navigator.pop(ctx);
                                            }),
                                      ])
                                    : Icon(Icons.verified_outlined, color: Theme.of(context).colorScheme.primary),
                              ),
                            );
                          }).toList())),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Đóng')),
                ],
              ));
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = <_QuickActionItem>[];

    if (widget.role == 'customer') {
      actions.addAll([
        _QuickActionItem(
          icon: Icons.delivery_dining,
          color: AppColors.accent,
          label: 'Đăng ký tài xế',
          onTap: () => _form('Đăng ký tài xế',
              ['Số giấy phép lái xe', 'Loại xe (motorbike/car/van/truck/other)', 'Biển số xe'],
              (v) async { await _auth.applyAsDriver({'licenseNumber': v[0], 'vehicleType': v[1], 'vehiclePlate': v[2]}); }),
        ),
        _QuickActionItem(
          icon: Icons.business_outlined,
          color: const Color(0xFF7B2FFF),
          label: 'Đăng ký doanh nghiệp',
          onTap: () => _form('Đăng ký doanh nghiệp', ['Tên doanh nghiệp', 'Mã số thuế', 'Số điện thoại'],
              (v) async { await _auth.registerBusiness({'businessName': v[0], 'taxCode': v[1], 'phone': v[2]}); }),
        ),
      ]);
    } else if (widget.role == 'admin') {
      final scheme = Theme.of(context).colorScheme;
      final sections = [
        (Icons.fact_check_outlined, 'Hồ sơ tài xế', 'Xem hồ sơ đăng ký, duyệt hoặc ghi lý do từ chối.', _reviewQueue),
        (Icons.directions_car_outlined, 'Phương tiện', 'Kiểm tra thông tin xe và trạng thái xét duyệt.', _manageVehicles),
        (Icons.account_balance_wallet_outlined, 'Yêu cầu rút tiền', 'Kiểm tra và duyệt yêu cầu rút tiền về ngân hàng của tài xế.', _manageWithdrawals),
        (Icons.manage_accounts_outlined, 'Tài khoản', 'Kiểm tra tài khoản, khóa hoặc khôi phục quyền truy cập.', _manageAccounts),
      ];
      return LayoutBuilder(builder: (context, constraints) {
        const gap = 14.0;
        final columns = constraints.maxWidth >= 760 ? 3 : (constraints.maxWidth >= 490 ? 2 : 1);
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final section in sections)
            SizedBox(width: width, child: Card(
              margin: EdgeInsets.zero,
              color: scheme.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Icon(section.$1, color: scheme.primary, size: 22),
                  ),
                  const SizedBox(height: 15),
                  Text(section.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Text(section.$3, style: TextStyle(color: scheme.onSurfaceVariant, height: 1.4)),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : section.$4,
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text('Mở danh sách'),
                  ),
                ]),
              ),
            )),
        ]);
      });
    }

    if (actions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Thao tác nhanh'),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: actions
              .map((item) => GestureDetector(
                    onTap: _busy ? null : item.onTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: item.color.withValues(alpha: .3)),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(item.icon, color: item.color, size: 16),
                        const SizedBox(width: 8),
                        Text(item.label,
                            style: GoogleFonts.inter(
                              color: item.color,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            )),
                      ]),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _QuickActionItem {
  const _QuickActionItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
}
