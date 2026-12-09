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

  Future<void> _managePricingSettings() async {
    setState(() => _busy = true);
    try {
      final current = await _auth.adminPricingSettings();
      if (!mounted) return;
      final commissionCtrl = TextEditingController(
        text: '${current['commissionPercent'] ?? 20}',
      );
      final rideCommissionCtrl = TextEditingController(
        text: '${current['rideCommissionPercent'] ?? 20}',
      );
      final shopCommissionCtrl = TextEditingController(
        text: '${current['shopCommissionPercent'] ?? 15}',
      );
      final includedWeightCtrl = TextEditingController(
        text: '${current['includedWeightKg'] ?? 2}',
      );
      final feePerKgCtrl = TextEditingController(
        text: '${current['feePerKg'] ?? 5000}',
      );
      final divisorCtrl = TextEditingController(
        text: '${current['volumeDivisor'] ?? 6000}',
      );
      var applyAll = true;
      var saving = false;
      String? error;

      final savedMessage = await showDialog<String>(
        context: context,
        builder: (dialogCtx) => StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final pct = double.tryParse(commissionCtrl.text) ?? 20;
            final shopPct = double.tryParse(
                    shopCommissionCtrl.text.replaceAll(',', '.')) ??
                15;
            final incKg = double.tryParse(includedWeightCtrl.text) ?? 2;
            final perKg = double.tryParse(feePerKgCtrl.text) ?? 5000;
            final div = double.tryParse(divisorCtrl.text) ?? 6000;
            final sampleKeep = (100000 * (1 - pct.clamp(0, 80) / 100)).round();
            final sampleShopKeep =
                (50000 * (1 - shopPct.clamp(0, 80) / 100)).round();
            final sampleExtra = ((5 - incKg).clamp(0, 100) * perKg).round();
            return AlertDialog(
              title: Text(
                'Cài đặt chiết khấu & khối lượng',
                style: GoogleFonts.inter(fontWeight: FontWeight.w700),
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: commissionCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Chiết khấu giao hàng (%)',
                          helperText: 'VD: 20 nghĩa là tài xế nhận 80% cước phí',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: rideCommissionCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Chiết khấu chở khách (%)',
                          helperText: 'Phần nền tảng thu trên cước chuyến xe, từ 0 đến 80%',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: shopCommissionCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Phí sàn cửa hàng mỗi món bán ra (%)',
                          helperText:
                              'Phần trăm nền tảng thu trên giá mỗi món ăn/nước uống bán ra (0–80%)',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: includedWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Khối lượng miễn phí mặc định (kg)',
                          helperText: 'Khối lượng đã bao gồm trong giá cơ bản',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: feePerKgCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Phí vượt mỗi kg (VNĐ)',
                          helperText: 'Áp dụng cho phần kg vượt mức miễn phí',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: divisorCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Hệ số quy đổi thể tích (cm³/kg)',
                          helperText:
                              'Công thức: (Dài × Rộng × Cao) / hệ số (VD: 6000)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: applyAll,
                        onChanged: (v) =>
                            setDialogState(() => applyAll = v ?? true),
                        title: const Text(
                          'Áp dụng cách tính khối lượng cho tất cả bảng giá dịch vụ',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Xem nhanh: Đơn 100.000đ → tài xế nhận ${sampleKeep}đ · Món 50.000đ → quán nhận ${sampleShopKeep}đ · Kiện 5kg phụ phí vượt cân: ${sampleExtra}đ${div > 0 ? ' · Quy đổi thể tích chia ${div.round()}' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 8),
                        Text(error!,
                            style: const TextStyle(
                                color: AppColors.error, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final cVal = double.tryParse(commissionCtrl.text);
                          final rideVal = double.tryParse(
                              rideCommissionCtrl.text.replaceAll(',', '.'));
                          final shopVal = double.tryParse(
                              shopCommissionCtrl.text.replaceAll(',', '.'));
                          final wVal = double.tryParse(includedWeightCtrl.text);
                          final fVal = double.tryParse(feePerKgCtrl.text);
                          final dVal = double.tryParse(divisorCtrl.text);
                          if (cVal == null ||
                              cVal < 0 ||
                              cVal > 80 ||
                              rideVal == null ||
                              !rideVal.isFinite ||
                              rideVal < 0 ||
                              rideVal > 80 ||
                              shopVal == null ||
                              !shopVal.isFinite ||
                              shopVal < 0 ||
                              shopVal > 80 ||
                              wVal == null ||
                              wVal < 0 ||
                              fVal == null ||
                              fVal < 0 ||
                              dVal == null ||
                              dVal < 0) {
                            setDialogState(() => error =
                                'Vui lòng nhập số hợp lệ (chiết khấu 0–80%).');
                            return;
                          }
                          setDialogState(() {
                            saving = true;
                            error = null;
                          });
                          try {
                            final res = await _auth.updateAdminPricingSettings(
                              commissionPercent: cVal,
                              rideCommissionPercent: rideVal,
                              shopCommissionPercent: shopVal,
                              includedWeightKg: wVal,
                              feePerKg: fVal,
                              volumeDivisor: dVal,
                              applyToAllServices: applyAll,
                            );
                            if (dialogCtx.mounted) {
                              Navigator.pop(
                                dialogCtx,
                                res['message']?.toString() ?? 'Đã lưu cài đặt.',
                              );
                            }
                          } on AuthException catch (e) {
                            setDialogState(() {
                              saving = false;
                              error = e.message;
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Lưu & Áp dụng'),
                ),
              ],
            );
          },
        ),
      );
      commissionCtrl.dispose();
      rideCommissionCtrl.dispose();
      shopCommissionCtrl.dispose();
      includedWeightCtrl.dispose();
      feePerKgCtrl.dispose();
      divisorCtrl.dispose();
      if (savedMessage != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(savedMessage)));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _vietQrBankCode(String bankName) {
    final n = bankName.toLowerCase();
    const map = <(String, String)>[
      ('vietcombank', 'VCB'),
      ('vcb', 'VCB'),
      ('techcombank', 'TCB'),
      ('tcb', 'TCB'),
      ('mb', 'MB'),
      ('quân đội', 'MB'),
      ('bidv', 'BIDV'),
      ('vietin', 'ICB'),
      ('icb', 'ICB'),
      ('agribank', 'VBA'),
      ('vba', 'VBA'),
      ('acb', 'ACB'),
      ('vpbank', 'VPB'),
      ('vpb', 'VPB'),
      ('tpbank', 'TPB'),
      ('tpb', 'TPB'),
      ('sacombank', 'STB'),
      ('stb', 'STB'),
      ('vib', 'VIB'),
      ('hdbank', 'HDB'),
      ('ocb', 'OCB'),
      ('msb', 'MSB'),
      ('shb', 'SHB'),
      ('eximbank', 'EIB'),
      ('seabank', 'SEAB'),
      ('lpbank', 'LPB'),
      ('lienviet', 'LPB'),
      ('nam a', 'NAB'),
      ('abbank', 'ABB'),
      ('bac a', 'BAB'),
      ('cake', 'CAKE'),
      ('timo', 'TIMO'),
    ];
    for (final (k, code) in map) {
      if (n.contains(k)) return code;
    }
    return Uri.encodeComponent(bankName.replaceAll(RegExp(r'\s+'), ''));
  }

  Future<bool> _showAdminWithdrawalQrDialog(
    Map<String, dynamic> row,
    String Function(double) fmt,
  ) async {
    final id = (row['id'] as num).toInt();
    final bankName = (row['bankName'] ?? '').toString().trim();
    final accountNumber = (row['accountNumber'] ?? '').toString().trim();
    final accountHolder = (row['accountHolder'] ?? '').toString().trim();
    final amount = (row['amount'] as num?)?.toDouble() ?? 0.0;
    final addInfo = 'TT rut tien #$id';
    final qrUrl =
        'https://img.vietqr.io/image/${_vietQrBankCode(bankName)}-${Uri.encodeComponent(accountNumber)}-compact2.png'
        '?amount=${amount.round()}'
        '&addInfo=${Uri.encodeComponent(addInfo)}'
        '&accountName=${Uri.encodeComponent(accountHolder)}';
    final noteCtrl = TextEditingController();
    var saving = false;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(
            'Thanh toán QR · Yêu cầu #$id',
            style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.accent.withValues(alpha: .35),
                      ),
                    ),
                    child: Center(
                      child: Image.network(
                        qrUrl,
                        width: 240,
                        height: 280,
                        fit: BoxFit.contain,
                        webHtmlElementStrategy:
                            WebHtmlElementStrategy.prefer,
                        errorBuilder: (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Không tải được ảnh mã QR. Vui lòng chuyển khoản theo thông tin bên dưới.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ngân hàng: $bankName',
                            style: GoogleFonts.inter(fontSize: 12.5)),
                        Text('STK: $accountNumber · $accountHolder',
                            style: GoogleFonts.inter(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                        Text('Số tiền: ${fmt(amount)}',
                            style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent)),
                        Text('Nội dung CK: $addInfo',
                            style: GoogleFonts.inter(fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mã giao dịch / Ghi chú (không bắt buộc)',
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton.icon(
              onPressed: saving
                  ? null
                  : () async {
                      setDlgState(() => saving = true);
                      try {
                        final note = noteCtrl.text.trim().isEmpty
                            ? 'Admin đã chuyển khoản'
                            : noteCtrl.text.trim();
                        await _auth.reviewAdminWithdrawal(id, 'approved', note);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on AuthException catch (e) {
                        setDlgState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.message)));
                        }
                      }
                    },
              icon: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_circle_rounded, size: 18),
              label: Text(
                  saving ? 'Đang lưu...' : 'Xác nhận đã thanh toán'),
            ),
          ],
        ),
      ),
    );
    noteCtrl.dispose();
    return confirmed == true;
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
          title: Text('Yêu cầu rút tiền',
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
                        'approved' => 'Đã thanh toán',
                        'rejected' => 'Từ chối',
                        _ => 'Chờ thanh toán',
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
                            '${row['driverName'] ?? 'Người dùng'} · ${fmt(amount)}',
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
                                  FilledButton.tonalIcon(
                                    onPressed: () async {
                                      final paid =
                                          await _showAdminWithdrawalQrDialog(
                                              row, fmt);
                                      if (!paid) return;
                                      if (dialogContext.mounted) {
                                        Navigator.pop(dialogContext);
                                      }
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(const SnackBar(
                                                content: Text(
                                                    'Đã xác nhận thanh toán yêu cầu rút tiền.')));
                                      }
                                    },
                                    icon: const Icon(Icons.qr_code_2_rounded,
                                        size: 18),
                                    label: const Text('QR & Duyệt',
                                        style: TextStyle(fontSize: 12)),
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
                                                      'Đã từ chối và hoàn tiền về ví.')));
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

  Future<void> _manageBusinesses() async {
    setState(() => _busy = true);
    try {
      final list = await _auth.adminBusinesses();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Cửa hàng / Người bán (Business)',
              style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 560,
            child: list.isEmpty
                ? const Text('Chưa có cửa hàng / doanh nghiệp nào đăng ký.')
                : ListView(
                    shrinkWrap: true,
                    children: list.map((raw) {
                      final b = raw as Map<String, dynamic>;
                      final status = b['status']?.toString() ?? 'pending';
                      final isActive = status == 'active';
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
                            b['businessName']?.toString() ?? 'Cửa hàng',
                            style:
                                GoogleFonts.inter(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${b['ownerName'] ?? ''} (${b['ownerEmail'] ?? ''}) · ${b['phone'] ?? 'Chưa có SĐT'} · $status',
                            style: GoogleFonts.inter(fontSize: 12),
                          ),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              if (!isActive)
                                IconButton(
                                  tooltip: 'Duyệt mở bán',
                                  icon: Icon(Icons.check_circle,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  onPressed: () async {
                                    await _auth.setAdminBusinessStatus(
                                        (b['id'] as num).toInt(), 'active');
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                ),
                              if (status != 'disabled')
                                IconButton(
                                  tooltip: 'Tạm khóa',
                                  icon: const Icon(Icons.block,
                                      color: AppColors.error),
                                  onPressed: () async {
                                    await _auth.setAdminBusinessStatus(
                                        (b['id'] as num).toInt(), 'disabled');
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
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
        (Icons.storefront_outlined, 'Cửa hàng / Business', 'Duyệt đăng ký người bán hàng và quản lý trạng thái mở bán của cửa hàng.', _manageBusinesses),
        (Icons.directions_car_outlined, 'Phương tiện', 'Kiểm tra thông tin xe và trạng thái xét duyệt.', _manageVehicles),
        (Icons.account_balance_wallet_outlined, 'Yêu cầu rút tiền', 'Kiểm tra và duyệt yêu cầu rút tiền về ngân hàng của tài xế.', _manageWithdrawals),
        (Icons.tune_rounded, 'Chiết khấu & Khối lượng', 'Cài đặt % chiết khấu tài xế và công thức tính khối lượng áp dụng chung cho các dịch vụ.', _managePricingSettings),
        (
          Icons.confirmation_number_outlined,
          'Voucher giảm giá',
          'Tạo mã, chỉnh phần trăm giảm và bật hoặc tắt voucher cho khách hàng.',
          () => showDialog<void>(
                context: context,
                builder: (_) => const AdminVouchersDialog(),
              ),
        ),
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
