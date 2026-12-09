import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class AdminWithdrawalsView extends StatefulWidget {
  const AdminWithdrawalsView({super.key});

  @override
  State<AdminWithdrawalsView> createState() => _AdminWithdrawalsViewState();
}

class _AdminWithdrawalsViewState extends State<AdminWithdrawalsView> {
  final _auth = AuthService();
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _auth.adminWithdrawals();
      if (!mounted) return;
      setState(() {
        _rows = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không tải được danh sách yêu cầu rút tiền.';
        _loading = false;
      });
    }
  }

  String _fmtVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  String _fmtDate(dynamic raw) {
    final dt = DateTime.tryParse((raw ?? '').toString())?.toLocal();
    if (dt == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)} · ${two(dt.day)}/${two(dt.month)}/${dt.year}';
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

  Future<void> _openVietQrPayDialog(Map<String, dynamic> row) async {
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
          title: Row(
            children: [
              const Icon(Icons.qr_code_2_rounded, color: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Thanh toán QR · #$id',
                  style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 390,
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
                        Text(
                          'Người nhận: $accountHolder (${row['driverName'] ?? ''})',
                          style: GoogleFonts.inter(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text('Ngân hàng: $bankName',
                            style: GoogleFonts.inter(fontSize: 12.5)),
                        Text('Số tài khoản: $accountNumber',
                            style: GoogleFonts.inter(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text('Số tiền chuyển: ${_fmtVnd(amount)}',
                            style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent)),
                        Text('Nội dung CK: $addInfo',
                            style: GoogleFonts.inter(fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Quét mã QR bằng app ngân hàng để chuyển tiền, sau đó bấm "Xác nhận đã thanh toán" để đổi trạng thái đơn.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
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
              child: const Text('Đóng'),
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
              label: Text(saving ? 'Đang lưu...' : 'Xác nhận đã thanh toán'),
            ),
          ],
        ),
      ),
    );
    noteCtrl.dispose();
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã xác nhận thanh toán yêu cầu rút tiền thành công!'),
        ),
      );
      _load();
    }
  }

  Future<void> _rejectWithdrawal(Map<String, dynamic> row) async {
    final id = (row['id'] as num).toInt();
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Từ chối yêu cầu rút #$id'),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Lý do từ chối *',
            hintText: 'VD: Sai số tài khoản ngân hàng',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              final r = ctrl.text.trim();
              if (r.length < 3) return;
              Navigator.pop(ctx, r);
            },
            child: const Text('Từ chối & Hoàn ví'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (reason == null || !mounted) return;
    try {
      await _auth.reviewAdminWithdrawal(id, 'rejected', reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã từ chối và hoàn tiền về ví.')),
        );
        _load();
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCnt = _rows.where((r) => r['status'] == 'pending').length;
    final filtered = _filter == 'all'
        ? _rows
        : _rows.where((r) => r['status'] == _filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (key, label) in [
                  ('all', 'Tất cả (${_rows.length})'),
                  ('pending', 'Chờ thanh toán ($pendingCnt)'),
                  ('approved', 'Đã thanh toán'),
                  ('rejected', 'Đã từ chối'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == key,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = key),
                  ),
                IconButton(
                  tooltip: 'Tải lại',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(_error!,
                  style: const TextStyle(color: AppColors.error)),
            ),
          )
        else if (filtered.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Center(
                child: Text('Chưa có yêu cầu rút tiền nào trong mục này.'),
              ),
            ),
          )
        else
          ...filtered.map((row) {
            final status = (row['status'] ?? 'pending').toString();
            final amount = (row['amount'] as num?)?.toDouble() ?? 0;
            final (statusLabel, statusColor) = switch (status) {
              'approved' => ('Đã thanh toán', AppColors.success),
              'rejected' => ('Đã từ chối', AppColors.error),
              _ => ('Chờ thanh toán', AppColors.warning),
            };
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        status == 'approved'
                            ? Icons.check_circle_rounded
                            : (status == 'rejected'
                                ? Icons.cancel_rounded
                                : Icons.qr_code_2_rounded),
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '#${row['id']} · ${row['driverName'] ?? 'Người dùng'}',
                                style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  statusLabel,
                                  style: GoogleFonts.inter(
                                    color: statusColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${row['bankName']} · STK: ${row['accountNumber']} · ${row['accountHolder']}',
                            style: GoogleFonts.inter(
                                fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${row['driverEmail'] ?? ''} · ${_fmtDate(row['createdAt'])}${row['adminNote'] != null && row['adminNote'].toString().isNotEmpty ? ' · Ghi chú: ${row['adminNote']}' : ''}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _fmtVnd(amount),
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.accent,
                          ),
                        ),
                        if (status == 'pending') ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: [
                              FilledButton.icon(
                                onPressed: () => _openVietQrPayDialog(row),
                                icon: const Icon(Icons.qr_code_2_rounded,
                                    size: 17),
                                label: const Text('Thanh toán QR'),
                              ),
                              OutlinedButton(
                                onPressed: () => _rejectWithdrawal(row),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                ),
                                child: const Text('Từ chối'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
