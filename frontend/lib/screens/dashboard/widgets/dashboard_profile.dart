part of '../dashboard_screen.dart';

Color get _profilePanelColor => AppColors.surfaceCard;
Color get _profileOutline => AppThemeController.isDark
    ? const Color(0xFF2B3D58)
    : const Color(0xFFDCE5F2);
Color get _profileLabel => AppColors.textSecondary;

BoxDecoration _profilePanel({bool identity = false}) => BoxDecoration(
      color: _profilePanelColor,
      gradient: identity
          ? (AppThemeController.isDark
              ? const LinearGradient(
                  colors: [Color(0xFF163650), Color(0xFF142238)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : AppGradients.heroBlue)
          : null,
      border: Border.all(color: _profileOutline),
      borderRadius: BorderRadius.circular(16),
      boxShadow: AppThemeController.isDark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: .05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
    );

class _ProfileView extends StatelessWidget {
  const _ProfileView({
    required this.future,
    required this.onRefresh,
    required this.onLogout,
  });
  final Future<Map<String, dynamic>> future;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;

  Future<void> _editProfile(
      BuildContext context, Map<String, dynamic> user) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _EditProfileDialog(user: user),
    );
    if (updated == true) onRefresh();
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(48),
                child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent)),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return _ErrorPanel(
                message: 'Không thể tải hồ sơ. Kiểm tra kết nối rồi thử lại.',
                onRetry: onRefresh,
              );
            }

            final user = snapshot.data!;
            final name = user['fullName'] as String? ?? 'Người dùng';
            final role = user['role'] as String? ?? 'customer';
            final note = (user['note'] as String? ?? '').trim();
            final fields = [
              (
                Icons.alternate_email_rounded,
                'Email đăng nhập',
                user['email'] as String? ?? ''
              ),
              (
                Icons.phone_outlined,
                'Số điện thoại',
                user['phone'] as String? ?? ''
              ),
              (Icons.home_outlined, 'Địa chỉ liên hệ', _profileAddress(user)),
              if (note.isNotEmpty)
                (Icons.sticky_note_2_outlined, 'Ghi chú', note),
            ];

            final contact = Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              decoration: _profilePanel(),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Thông tin liên hệ',
                        style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    for (final (index, field) in fields.indexed) ...[
                      if (index > 0)
                        Divider(height: 1, color: _profileOutline),
                      _ProfileInfoRow(
                          icon: field.$1, label: field.$2, value: field.$3),
                    ],
                  ]),
            );

            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _profilePanel(identity: true),
                    child: LayoutBuilder(
                        builder: (context, size) => Row(children: [
                              AppAvatar(name: name, size: 54),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(name,
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                        )),
                                    const SizedBox(height: 4),
                                    Text(_roleName(role),
                                        style: TextStyle(
                                            color: _profileLabel,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600)),
                                  ])),
                              const SizedBox(width: 8),
                              if (size.maxWidth < 248)
                                IconButton.outlined(
                                  tooltip: 'Chỉnh sửa hồ sơ',
                                  onPressed: () => _editProfile(context, user),
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 18),
                                )
                              else
                                OutlinedButton.icon(
                                  onPressed: () => _editProfile(context, user),
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 16),
                                  label: const Text('Chỉnh sửa'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.textPrimary,
                                    side: const BorderSide(
                                        color: Color(0xFF526E8A)),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                  ),
                                ),
                            ])),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(builder: (context, size) {
                    final secondaryPanel = role == 'driver'
                        ? const _DriverWalletPanel()
                        : _AddressBookPanel();
                    if (size.maxWidth >= 680) {
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: contact),
                            const SizedBox(width: 14),
                            Expanded(child: secondaryPanel),
                          ]);
                    }
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          contact,
                          const SizedBox(height: 14),
                          secondaryPanel,
                        ]);
                  }),
                  const SizedBox(height: 14),
                  const GoogleLinkCard(),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: onLogout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(
                          color: AppColors.error.withValues(alpha: .5)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text(
                      'Đăng xuất tài khoản',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ]);
          },
        ),
      );
}

class _DriverWalletPanel extends StatefulWidget {
  const _DriverWalletPanel();

  @override
  State<_DriverWalletPanel> createState() => _DriverWalletPanelState();
}

class _DriverWalletPanelState extends State<_DriverWalletPanel> {
  final _auth = AuthService();
  late Future<Map<String, dynamic>> _wallet = _auth.getWallet();
  late Future<List<dynamic>> _banks = _auth.driverBankAccounts();
  late Future<List<dynamic>> _withdrawals = _auth.driverWithdrawals();

  void _reload() => setState(() {
        _wallet = _auth.getWallet();
        _banks = _auth.driverBankAccounts();
        _withdrawals = _auth.driverWithdrawals();
      });

  String _formatVnd(double amount) {
    final s = amount.toStringAsFixed(0);
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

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
                        await _auth.addDriverBankAccount(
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
      _reload();
    }
  }

  Future<void> _showWithdrawDialog(
      double balance, List<Map<String, dynamic>> banks) async {
    if (banks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vui lòng thêm tài khoản ngân hàng trước khi rút tiền.')),
      );
      await _showAddBankDialog();
      return;
    }
    if (balance < 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Số dư tối thiểu để yêu cầu rút tiền là 10.000 đ.')),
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
                          if (half >= 10000) {
                            amountCtrl.text = '$half';
                          }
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
                        await _auth.requestDriverWithdrawal(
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
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _profilePanel(),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _wallet,
        builder: (context, snapshot) {
          final wallet = snapshot.data;
          final balance = (wallet?['balance'] as num?)?.toDouble() ?? 0.0;
          final transactions =
              (wallet?['transactions'] as List?)?.cast<Map<String, dynamic>>() ??
                  const [];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ví điện tử & Rút tiền',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Làm mới ví',
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppColors.accent, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  ),
                )
              else if (snapshot.hasError)
                TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Không tải được ví. Thử lại'),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.account_balance_wallet_rounded,
                              color: Colors.white, size: 22),
                          SizedBox(width: 8),
                          Text(
                            'Số dư hiện tại',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatVnd(balance),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ── Tài khoản ngân hàng & nút Rút tiền ───
                FutureBuilder<List<dynamic>>(
                  future: _banks,
                  builder: (context, bankSnap) {
                    final banks = (bankSnap.data ?? [])
                        .whereType<Map<String, dynamic>>()
                        .toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => showWalletDepositFlow(
                                context,
                                auth: _auth,
                                onSuccess: _reload,
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.success,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.add_circle_outline_rounded,
                                  size: 17),
                              label: const Text('Nạp tiền'),
                            ),
                            FilledButton.icon(
                              onPressed: () =>
                                  _showWithdrawDialog(balance, banks),
                              icon: const Icon(Icons.account_balance_rounded,
                                  size: 17),
                              label: const Text('Yêu cầu rút tiền'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _showAddBankDialog,
                              icon:
                                  const Icon(Icons.add_card_rounded, size: 17),
                              label: const Text('Thêm NH'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Tài khoản ngân hàng',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (banks.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Chưa liên kết ngân hàng. Bấm "Thêm NH" để nhận tiền rút.',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12.5,
                              ),
                            ),
                          )
                        else
                          ...banks.map((b) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: _profileOutline),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.account_balance_outlined,
                                        color: AppColors.accent, size: 20),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${b['bankName']} · ${b['accountNumber']}',
                                            style: TextStyle(
                                              color: AppColors.textPrimary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            b['accountHolder']?.toString() ?? '',
                                            style: TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Xóa tài khoản',
                                      onPressed: () async {
                                        try {
                                          await _auth.deleteDriverBankAccount(
                                              (b['id'] as num).toInt());
                                          _reload();
                                        } on AuthException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(e.message)));
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18, color: AppColors.error),
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    );
                  },
                ),

                // ── Yêu cầu rút tiền đã gửi ──────────────
                FutureBuilder<List<dynamic>>(
                  future: _withdrawals,
                  builder: (context, wSnap) {
                    final items = (wSnap.data ?? [])
                        .whereType<Map<String, dynamic>>()
                        .toList();
                    if (items.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Text(
                          'Yêu cầu rút tiền',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...items.take(8).map((w) {
                          final status = (w['status'] ?? 'pending').toString();
                          final amount =
                              (w['amount'] as num?)?.toDouble() ?? 0.0;
                          final (label, color) = switch (status) {
                            'approved' => ('Đã duyệt', AppColors.success),
                            'rejected' => ('Từ chối', AppColors.error),
                            _ => ('Chờ duyệt', AppColors.warning),
                          };
                          final note = w['adminNote']?.toString().trim() ?? '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _profileOutline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${w['bankName']} · ${w['accountNumber']}',
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatVnd(amount),
                                      style: GoogleFonts.inter(
                                        color: AppColors.gold,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    StatusBadge(
                                      label: label,
                                      color: color,
                                      small: true,
                                    ),
                                    if (note.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          note,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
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

                const SizedBox(height: 14),
                Text(
                  'Lịch sử giao dịch',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (transactions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Chưa có giao dịch nào.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  ...transactions.map((tx) {
                    final type = (tx['type'] ?? '').toString();
                    final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                    final desc = (tx['description']?.toString() ?? '')
                        .replaceAll(
                            RegExp(r'\s*\(đã trừ \d+% chiết khấu\)'), '');
                    final isPositive = type != 'payment' && type != 'withdraw';
                    final color =
                        isPositive ? AppColors.success : AppColors.error;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _profileOutline),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isPositive
                                ? Icons.add_circle_rounded
                                : Icons.remove_circle_rounded,
                            color: color,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              desc.isEmpty ? 'Giao dịch ví' : desc,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${isPositive ? '+' : '-'}${_formatVnd(amount)}',
                            style: GoogleFonts.inter(
                              color: color,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, color: AppColors.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(label,
                    style: TextStyle(color: _profileLabel, fontSize: 12)),
                const SizedBox(height: 4),
                Text(value.trim().isEmpty ? 'Chưa cập nhật' : value,
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.35)),
              ])),
        ]),
      );
}

// ─── Address Book Panel ───────────────────────────────────────────────────────
class _AddressBookPanel extends StatefulWidget {
  @override
  State<_AddressBookPanel> createState() => _AddressBookPanelState();
}

class _AddressBookPanelState extends State<_AddressBookPanel> {
  final _auth = AuthService();
  late Future<List<dynamic>> _addresses = _auth.addresses();

  void _reload() => setState(() => _addresses = _auth.addresses());

  Future<void> _edit({Map<String, dynamic>? address}) async {
    final result = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _AddressEditor(address: address));
    if (result == null) return;
    try {
      if (address == null) {
        await _auth.addAddress(result);
      } else {
        await _auth.updateAddress((address['id'] as num).toInt(), result);
      }
      if (mounted) _reload();
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(Map<String, dynamic> address) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('Xóa địa chỉ?',
                    style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700)),
                content: Text('Xóa địa chỉ "${address['label']}"?',
                    style: GoogleFonts.inter(color: AppColors.textSecondary)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text('Hủy',
                          style: GoogleFonts.inter(
                              color: AppColors.textSecondary))),
                  GlowButton(
                      label: 'Xóa',
                      onPressed: () => Navigator.pop(ctx, true),
                      width: 80,
                      height: 38,
                      gradient: const LinearGradient(
                          colors: [AppColors.error, Color(0xFFCC2200)])),
                ]));
    if (yes != true) return;
    try {
      await _auth.deleteAddress((address['id'] as num).toInt());
      if (mounted) _reload();
    } on AuthException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(16),
      decoration: _profilePanel(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          children: [
            Text('Địa chỉ thường dùng',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            TextButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_location_alt_outlined, size: 16),
              label: const Text('Thêm địa chỉ'),
              style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<dynamic>>(
            future: _addresses,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return LinearProgressIndicator(
                    backgroundColor: AppColors.textMuted.withValues(alpha: .2),
                    color: AppColors.accent);
              }
              if (snapshot.hasError) {
                return Text('Không tải được danh sách địa chỉ.',
                    style: TextStyle(color: _profileLabel));
              }
              final values = snapshot.data ?? [];
              if (values.isEmpty) {
                return Text('Chưa có địa chỉ đã lưu.',
                    style: TextStyle(color: _profileLabel));
              }
              return Column(
                  children: values.map((raw) {
                final row = raw as Map<String, dynamic>;
                final isDefault =
                    row['isDefault'] == true || row['isDefault'] == 1;
                return Container(
                    margin: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: isDefault
                              ? AppColors.accent.withValues(alpha: .3)
                              : AppColors.textMuted.withValues(alpha: .15)),
                    ),
                    child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: AppDeco.iconBox(
                              isDefault
                                  ? AppColors.accent.withValues(alpha: .15)
                                  : AppColors.textMuted.withValues(alpha: .1),
                              radius: 10),
                          child: Icon(
                              isDefault
                                  ? Icons.home_rounded
                                  : Icons.location_on_outlined,
                              color: isDefault
                                  ? AppColors.accent
                                  : AppColors.textMuted,
                              size: 18),
                        ),
                        title: Text(
                            '${row['label']}${isDefault ? ' · Mặc định' : ''}',
                            style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                        subtitle: Text(
                            '${row['contactName']} · ${row['contactPhone']}\n${row['addressLine']}, ${row['ward'] ?? ''}, ${row['city']}',
                            style: GoogleFonts.inter(
                                color: AppColors.textSecondary, fontSize: 11)),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                            color: AppColors.surfaceElevated,
                            onSelected: (choice) async {
                              if (choice == 'edit') {
                                await _edit(address: row);
                              } else if (choice == 'delete') {
                                await _delete(row);
                              } else {
                                try {
                                  await _auth.setDefaultAddress(
                                      (row['id'] as num).toInt());
                                  if (mounted) _reload();
                                } on AuthException catch (e) {
                                  if (mounted)
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.message)));
                                }
                              }
                            },
                            itemBuilder: (_) => [
                                  if (!isDefault)
                                    PopupMenuItem(
                                        value: 'default',
                                        child: Text('Đặt làm mặc định',
                                            style: GoogleFonts.inter(
                                                color: AppColors.textPrimary))),
                                  PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Chỉnh sửa',
                                          style: GoogleFonts.inter(
                                              color: AppColors.textPrimary))),
                                  PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Xóa',
                                          style: GoogleFonts.inter(
                                              color: AppColors.error))),
                                ])));
              }).toList());
            }),
      ]));
}

// ─── Address Editor ───────────────────────────────────────────────────────────
class _AddressEditor extends StatefulWidget {
  const _AddressEditor({this.address});
  final Map<String, dynamic>? address;
  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  late final fields = <String, TextEditingController>{
    'label': TextEditingController(
        text: widget.address?['label'] as String? ?? 'Nhà'),
    'contactName': TextEditingController(
        text: widget.address?['contactName'] as String? ?? ''),
    'contactPhone': TextEditingController(
        text: widget.address?['contactPhone'] as String? ?? ''),
    'addressLine': TextEditingController(
        text: widget.address?['addressLine'] as String? ?? ''),
    'ward':
        TextEditingController(text: widget.address?['ward'] as String? ?? ''),
    'district': TextEditingController(
        text: widget.address?['district'] as String? ?? ''),
    'city':
        TextEditingController(text: widget.address?['city'] as String? ?? ''),
    'note':
        TextEditingController(text: widget.address?['note'] as String? ?? ''),
  };
  bool isDefault = false;

  @override
  void initState() {
    super.initState();
    isDefault = widget.address?['isDefault'] == true ||
        widget.address?['isDefault'] == 1;
  }

  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.address == null ? 'Thêm địa chỉ' : 'Sửa địa chỉ',
            style: GoogleFonts.inter(
                color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ...fields.entries.map((entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: entry.value,
                      maxLength: entry.key == 'note' ? 500 : null,
                      style: GoogleFonts.inter(
                          color: AppColors.textPrimary, fontSize: 13),
                      decoration: InputDecoration(
                          labelText: switch (entry.key) {
                        'label' => 'Tên gợi nhớ',
                        'contactName' => 'Người nhận',
                        'contactPhone' => 'Số điện thoại',
                        'addressLine' => 'Địa chỉ chi tiết',
                        'ward' => 'Phường/xã',
                        'district' => 'Quận/huyện',
                        'city' => 'Tỉnh/thành phố',
                        _ => 'Ghi chú',
                      }),
                    ),
                  )),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isDefault,
                  title: Text('Đặt làm địa chỉ mặc định',
                      style: GoogleFonts.inter(
                          color: AppColors.textPrimary, fontSize: 13)),
                  activeColor: AppColors.accent,
                  onChanged: (v) => setState(() => isDefault = v)),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Hủy',
                  style: GoogleFonts.inter(color: AppColors.textSecondary))),
          GlowButton(
            label: 'Lưu địa chỉ',
            onPressed: () {
              if (fields.entries
                  .where((e) => !['district', 'note'].contains(e.key))
                  .any((e) => e.value.text.trim().isEmpty)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Vui lòng nhập đủ thông tin địa chỉ.')));
                return;
              }
              final result = <String, dynamic>{
                for (final e in fields.entries) e.key: e.value.text.trim(),
                'isDefault': isDefault,
              };
              Navigator.pop(context, result);
            },
            width: 130,
            height: 42,
          ),
        ],
      );
}

// ─── Edit Profile Dialog ──────────────────────────────────────────────────────
class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.user});
  final Map<String, dynamic> user;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name =
      TextEditingController(text: widget.user['fullName'] as String? ?? '');
  late final _phone =
      TextEditingController(text: widget.user['phone'] as String? ?? '');
  late final _address =
      TextEditingController(text: widget.user['addressLine'] as String? ?? '');
  late final _ward =
      TextEditingController(text: widget.user['ward'] as String? ?? '');
  late final _city =
      TextEditingController(text: widget.user['city'] as String? ?? '');
  late final _note =
      TextEditingController(text: widget.user['note'] as String? ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _ward.dispose();
    _city.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AuthService().updateProfile(
        fullName: _name.text,
        phone: _phone.text,
        addressLine: _address.text,
        ward: _ward.text,
        city: _city.text,
        note: _note.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.message), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Chỉnh sửa hồ sơ',
              style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Cập nhật thông tin liên hệ và địa chỉ.',
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 13)),
        ]),
        content: SizedBox(
          width: 500,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .58),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...[
                      (
                        _name,
                        'Họ và tên',
                        Icons.person_outline_rounded,
                        (String? v) => v == null || v.trim().isEmpty
                            ? 'Nhập họ tên.'
                            : null
                      ),
                      (
                        _phone,
                        'Số điện thoại',
                        Icons.phone_outlined,
                        (String? v) => v == null ||
                                !RegExp(r'^[+0-9() .-]{8,24}$')
                                    .hasMatch(v.trim())
                            ? 'Số điện thoại chưa hợp lệ.'
                            : null
                      ),
                      (
                        _address,
                        'Địa chỉ chi tiết',
                        Icons.home_outlined,
                        (String? v) => v == null || v.trim().isEmpty
                            ? 'Nhập địa chỉ.'
                            : null
                      ),
                      (_ward, 'Phường/xã', Icons.location_on_outlined, null),
                      (
                        _city,
                        'Tỉnh/thành phố',
                        Icons.map_outlined,
                        (String? v) => v == null || v.trim().isEmpty
                            ? 'Nhập tỉnh/thành phố.'
                            : null
                      ),
                    ].map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TextFormField(
                          controller: t.$1,
                          style: GoogleFonts.inter(
                              color: AppColors.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                              labelText: t.$2, prefixIcon: Icon(t.$3)),
                          validator: t.$4,
                        ))),
                    TextFormField(
                      controller: _note,
                      maxLength: 500,
                      maxLines: 3,
                      style: GoogleFonts.inter(
                          color: AppColors.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú địa chỉ (không bắt buộc)',
                        prefixIcon: Icon(Icons.sticky_note_2_outlined),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text('Hủy',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          GlowButton(
            label: 'Lưu thay đổi',
            icon: Icons.check_rounded,
            onPressed: _saving ? null : _save,
            isLoading: _saving,
            width: 150,
            height: 44,
          ),
        ],
      );
}
