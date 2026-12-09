import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _auth = AuthService();
  Future<Map<String, dynamic>>? _walletFuture;
  Future<List<dynamic>>? _banksFuture;
  Future<List<dynamic>>? _withdrawalsFuture;

  @override
  void initState() {
    super.initState();
    _walletFuture = _loadWallet();
    _banksFuture = _auth.walletBankAccounts();
    _withdrawalsFuture = _auth.walletWithdrawals();
  }

  Future<Map<String, dynamic>> _loadWallet() async {
    try {
      return await _auth.getWallet();
    } catch (e) {
      throw Exception('Không thể tải thông tin ví: $e');
    }
  }

  void _refresh() => setState(() {
        _walletFuture = _loadWallet();
        _banksFuture = _auth.walletBankAccounts();
        _withdrawalsFuture = _auth.walletWithdrawals();
      });

  Future<void> _showAddBankDialog() async {
    const popularBanks = [
      'Vietcombank',
      'Techcombank',
      'MB Bank',
      'BIDV',
      'VietinBank',
      'Agribank',
      'ACB',
      'VPBank',
      'TPBank',
      'Sacombank',
      'Ngân hàng khác',
    ];
    var selectedBank = popularBanks.first;
    final customBankCtrl = TextEditingController();
    final numberCtrl = TextEditingController();
    final holderCtrl = TextEditingController();
    var saving = false;
    String? error;

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'Thêm tài khoản ngân hàng',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedBank,
                    dropdownColor: AppColors.surfaceElevated,
                    decoration: const InputDecoration(
                      labelText: 'Ngân hàng',
                      isDense: true,
                    ),
                    items: [
                      for (final b in popularBanks)
                        DropdownMenuItem(value: b, child: Text(b)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedBank = v);
                    },
                  ),
                  if (selectedBank == 'Ngân hàng khác') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customBankCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên ngân hàng',
                        hintText: 'VD: SHB, HDBank, OCB...',
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: numberCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Số tài khoản',
                      hintText: 'Nhập số tài khoản nhận tiền',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: holderCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Tên chủ tài khoản',
                      hintText: 'VD: NGUYEN VAN A',
                      isDense: true,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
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
              onPressed: saving ? null : () => Navigator.pop(dialogCtx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final bankName = selectedBank == 'Ngân hàng khác'
                          ? customBankCtrl.text.trim()
                          : selectedBank;
                      final accNum = numberCtrl.text.trim();
                      final holder = holderCtrl.text.trim();
                      if (bankName.length < 2 ||
                          accNum.length < 6 ||
                          holder.length < 2) {
                        setDialogState(() => error =
                            'Vui lòng nhập đủ tên ngân hàng, số tài khoản (≥6 số) và chủ tài khoản.');
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await _auth.addWalletBankAccount(
                          bankName: bankName,
                          accountNumber: accNum,
                          accountHolder: holder,
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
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
                  : const Text('Lưu ngân hàng'),
            ),
          ],
        ),
      ),
    );
    customBankCtrl.dispose();
    numberCtrl.dispose();
    holderCtrl.dispose();
    if (added == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm tài khoản ngân hàng.')),
      );
      _refresh();
    }
  }

  Future<void> _showWithdrawDialog(
      double balance, List<Map<String, dynamic>> banks) async {
    if (banks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng thêm tài khoản ngân hàng trước khi rút tiền.'),
        ),
      );
      await _showAddBankDialog();
      return;
    }
    if (balance < 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Số dư tối thiểu để yêu cầu rút tiền là 10.000 đ.'),
        ),
      );
      return;
    }
    var selectedBankId = (banks.first['id'] as num).toInt();
    final amountCtrl = TextEditingController(text: balance.toStringAsFixed(0));
    var submitting = false;
    String? error;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'Yêu cầu rút tiền',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Số dư khả dụng: ${_formatVnd(balance)}',
                    style: GoogleFonts.inter(
                      color: AppColors.success,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: selectedBankId,
                    dropdownColor: AppColors.surfaceElevated,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tài khoản nhận tiền',
                      isDense: true,
                    ),
                    items: [
                      for (final b in banks)
                        DropdownMenuItem(
                          value: (b['id'] as num).toInt(),
                          child: Text(
                            '${b['bankName']} · ${b['accountNumber']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedBankId = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Số tiền muốn rút (VNĐ)',
                      hintText: 'Tối thiểu 10.000 đ',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('50% số dư'),
                        onPressed: () {
                          final half = (balance * 0.5).floor();
                          if (half >= 10000) amountCtrl.text = '$half';
                        },
                      ),
                      ActionChip(
                        label: const Text('Rút toàn bộ'),
                        onPressed: () {
                          amountCtrl.text = '${balance.floor()}';
                        },
                      ),
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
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
              onPressed:
                  submitting ? null : () => Navigator.pop(dialogCtx, false),
              child: const Text('Hủy'),
            ),
            FilledButton.icon(
              onPressed: submitting
                  ? null
                  : () async {
                      final amount = double.tryParse(
                              amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
                          0;
                      if (amount < 10000 || amount > balance) {
                        setDialogState(() => error =
                            'Số tiền phải từ 10.000 đ đến ${_formatVnd(balance)}.');
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        error = null;
                      });
                      try {
                        await _auth.requestWalletWithdrawal(
                          bankAccountId: selectedBankId,
                          amount: amount,
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
                      } on AuthException catch (e) {
                        setDialogState(() {
                          submitting = false;
                          error = e.message;
                        });
                      }
                    },
              icon: submitting
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 16),
              label: const Text('Gửi yêu cầu'),
            ),
          ],
        ),
      ),
    );
    amountCtrl.dispose();
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Đã gửi yêu cầu rút tiền! Quản trị viên sẽ kiểm tra và duyệt.'),
        ),
      );
      _refresh();
    }
  }

  Future<void> _showDepositDialog() async {
    final amountCtrl = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Nạp tiền vào ví', style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nhập số tiền cần nạp (10,000đ - 500,000,000đ)', 
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.inter(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Số tiền (VNĐ)',
                hintText: 'VD: 100000',
                prefixIcon: const Icon(Icons.attach_money),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickAmount('50,000đ', 50000, amountCtrl),
                _buildQuickAmount('100,000đ', 100000, amountCtrl),
                _buildQuickAmount('200,000đ', 200000, amountCtrl),
                _buildQuickAmount('500,000đ', 500000, amountCtrl),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final amount = double.tryParse(amountCtrl.text.trim());
              if (amount != null && amount >= 10000 && amount <= 500000000) {
                Navigator.pop(context, amount);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Số tiền không hợp lệ')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7B2FFF)),
            child: Text('Tiếp tục', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (result != null) {
      await _processDeposit(result);
    }
  }

  Widget _buildQuickAmount(String label, double amount, TextEditingController ctrl) {
    return InkWell(
      onTap: () => ctrl.text = amount.toStringAsFixed(0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF7B2FFF).withOpacity(0.3)),
        ),
        child: Text(label, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF7B2FFF), fontWeight: FontWeight.w600)),
      ),
    );
  }

  Future<void> _processDeposit(double amount) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final result = await _auth.createDeposit(amount);
      Navigator.pop(context); // Close loading

      final paymentUrl = result['paymentUrl'] as String?;
      if (paymentUrl != null) {
        // Hiển thị dialog với link thanh toán
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.surfaceElevated,
            title: Text('Chuyển đến VNPay', style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.payment, size: 64, color: Color(0xFF7B2FFF)),
                const SizedBox(height: 16),
                Text(
                  'Vui lòng sao chép link bên dưới và dán vào trình duyệt để thanh toán qua VNPay',
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    paymentUrl,
                    style: GoogleFonts.robotoMono(fontSize: 11, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _refresh();
                },
                child: Text('Đóng', style: GoogleFonts.inter(color: AppColors.textSecondary)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context); // Close loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    }
  }

  String _formatVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text('Ví của tôi', style: GoogleFonts.inter(fontWeight: FontWeight.w800)),
        backgroundColor: AppColors.surface,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _walletFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Lỗi: ${snapshot.error}'));
            }

            final wallet = snapshot.data!;
            final balance = (wallet['balance'] as num?)?.toDouble() ?? 0.0;
            final transactions = (wallet['transactions'] as List?)?.cast<Map<String, dynamic>>() ?? [];

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7B2FFF), Color(0xFFB347FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.account_balance_wallet, color: Colors.white, size: 32),
                        const SizedBox(height: 16),
                        Text('Số dư', style: GoogleFonts.inter(color: Colors.white70, fontSize: 13)),
                        Text(
                          _formatVnd(balance),
                          style: GoogleFonts.inter(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 20),
                        FutureBuilder<List<dynamic>>(
                          future: _banksFuture,
                          builder: (context, bankSnap) {
                            final banks = (bankSnap.data ?? [])
                                .whereType<Map<String, dynamic>>()
                                .toList();
                            return Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                ElevatedButton(
                                  onPressed: () => _showDepositDialog(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 22, vertical: 14),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.add_circle_outline,
                                          color: Color(0xFF7B2FFF)),
                                      const SizedBox(width: 8),
                                      Text('Nạp tiền',
                                          style: GoogleFonts.inter(
                                              color: const Color(0xFF7B2FFF),
                                              fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _showWithdrawDialog(balance, banks),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(
                                        color: Colors.white70, width: 1.4),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 14),
                                  ),
                                  icon: const Icon(
                                      Icons.account_balance_rounded,
                                      size: 18),
                                  label: Text('Rút tiền',
                                      style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w700)),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Tài khoản ngân hàng
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tài khoản ngân hàng',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showAddBankDialog,
                        icon: const Icon(Icons.add_card_rounded,
                            size: 17, color: AppColors.accent),
                        label: Text('Thêm ngân hàng',
                            style: GoogleFonts.inter(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<List<dynamic>>(
                    future: _banksFuture,
                    builder: (context, bankSnap) {
                      final banks = (bankSnap.data ?? [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      if (banks.isEmpty) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Chưa có tài khoản ngân hàng. Bấm "Thêm ngân hàng" để liên kết và rút tiền.',
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        );
                      }
                      return Column(
                        children: banks
                            .map((b) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 11),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                          Icons.account_balance_outlined,
                                          color: AppColors.accent,
                                          size: 22),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${b['bankName']} · ${b['accountNumber']}',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              b['accountHolder']?.toString() ??
                                                  '',
                                              style: GoogleFonts.inter(
                                                color: AppColors.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Xóa tài khoản',
                                        onPressed: () async {
                                          try {
                                            await _auth
                                                .deleteWalletBankAccount(
                                                    (b['id'] as num).toInt());
                                            _refresh();
                                          } on AuthException catch (e) {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(SnackBar(
                                                      content:
                                                          Text(e.message)));
                                            }
                                          }
                                        },
                                        icon: const Icon(Icons.delete_outline,
                                            color: AppColors.error, size: 19),
                                      ),
                                    ],
                                  ),
                                ))
                            .toList(),
                      );
                    },
                  ),

                  // Yêu cầu rút tiền
                  FutureBuilder<List<dynamic>>(
                    future: _withdrawalsFuture,
                    builder: (context, wSnap) {
                      final items = (wSnap.data ?? [])
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      if (items.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          Text(
                            'Yêu cầu rút tiền',
                            style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...items.take(8).map((w) {
                            final st = (w['status'] ?? 'pending').toString();
                            final amt =
                                (w['amount'] as num?)?.toDouble() ?? 0.0;
                            final (stLabel, stColor) = switch (st) {
                              'approved' => ('Đã duyệt', AppColors.success),
                              'rejected' => ('Từ chối', AppColors.error),
                              _ => ('Chờ duyệt', AppColors.warning),
                            };
                            final note = w['adminNote']?.toString().trim() ?? '';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${w['bankName']} · ${w['accountNumber']}',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _formatVnd(amt),
                                        style: GoogleFonts.inter(
                                          color: AppColors.gold,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color:
                                              stColor.withValues(alpha: .15),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          stLabel,
                                          style: GoogleFonts.inter(
                                            color: stColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (note.isNotEmpty) ...[
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            note,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              color: AppColors.textSecondary,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 24),
                  
                  // Lịch sử giao dịch
                  Text(
                    'Lịch sử giao dịch',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  if (transactions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.receipt_long_outlined, size: 48, color: AppColors.textSecondary),
                            const SizedBox(height: 12),
                            Text(
                              'Chưa có giao dịch nào',
                              style: GoogleFonts.inter(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...transactions.map((tx) {
                      final type = tx['type'] as String;
                      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                      final desc = (tx['description'] as String? ?? '')
                          .replaceAll(
                              RegExp(r'\s*\(đã trừ \d+% chiết khấu\)'), '');
                      final createdAt = tx['createdAt'] as String? ?? '';
                      final status = tx['status'] as String? ?? 'completed';
                      
                      IconData icon;
                      Color color;
                      String prefix;
                      
                      switch (type) {
                        case 'deposit':
                          icon = Icons.add_circle;
                          color = Colors.green;
                          prefix = '+';
                          break;
                        case 'payment':
                          icon = Icons.payment;
                          color = Colors.red;
                          prefix = '-';
                          break;
                        case 'bonus':
                          icon = Icons.card_giftcard;
                          color = Colors.orange;
                          prefix = '+';
                          break;
                        case 'refund':
                          icon = Icons.refresh;
                          color = Colors.blue;
                          prefix = '+';
                          break;
                        default:
                          icon = Icons.receipt;
                          color = AppColors.textSecondary;
                          prefix = '';
                      }
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: color.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, color: color, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    desc,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    createdAt,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$prefix${_formatVnd(amount)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                                if (status != 'completed')
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: status == 'pending' ? Colors.orange : Colors.red,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      status == 'pending' ? 'Đang xử lý' : 'Thất bại',
                                      style: GoogleFonts.inter(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
