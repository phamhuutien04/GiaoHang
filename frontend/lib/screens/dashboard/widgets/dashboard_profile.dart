part of '../dashboard_screen.dart';

// ─── Profile View ─────────────────────────────────────────────────────────────
class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.future, required this.onRefresh});
  final Future<Map<String, dynamic>> future;
  final VoidCallback onRefresh;

  Future<void> _editProfile(BuildContext context, Map<String, dynamic> user) async {
    final updated = await showDialog<bool>(context: context, builder: (_) => _EditProfileDialog(user: user));
    if (updated == true) onRefresh();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hồ sơ cá nhân',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 6),
          Text('Thông tin tài khoản ShipMatch AI của bạn.',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14)),
          const SizedBox(height: 24),
          FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(60),
                  child: Center(child: CircularProgressIndicator(color: AppColors.accent)),
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return _ErrorPanel(
                    message: 'Không thể tải hồ sơ. Kiểm tra kết nối rồi thử lại.',
                    onRetry: onRefresh);
              }
              final user = snapshot.data!;
              final name = user['fullName'] as String? ?? 'Người dùng';
              final email = user['email'] as String? ?? '';
              final role = user['role'] as String? ?? 'customer';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Edit button ───────────────────────
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () => _editProfile(context, user),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.accent.withValues(alpha: .3)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.edit_outlined, color: AppColors.accent, size: 15),
                          const SizedBox(width: 7),
                          Text('Chỉnh sửa hồ sơ',
                              style: GoogleFonts.inter(color: AppColors.accent, fontSize: 13, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Identity card ─────────────────────
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: AppDeco.card(),
                    child: Row(children: [
                      AppAvatar(name: name, size: 72),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name,
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              )),
                          const SizedBox(height: 4),
                          Text(email,
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
                          const SizedBox(height: 10),
                          Row(children: [
                            StatusBadge(label: _roleName(role), color: AppColors.accent),
                            const SizedBox(width: 8),
                            StatusBadge(label: 'Đang hoạt động', color: AppColors.success),
                          ]),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // ── Info card ─────────────────────────
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: AppDeco.card(),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Thông tin tài khoản',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          )),
                      const SizedBox(height: 18),
                      _ProfileInfoRow(icon: Icons.badge_outlined, label: 'Họ và tên', value: name),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.alternate_email_rounded, label: 'Email đăng nhập', value: email),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.manage_accounts_outlined, label: 'Loại tài khoản', value: _roleName(role)),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.phone_outlined, label: 'Số điện thoại', value: user['phone'] as String? ?? 'Chưa cập nhật'),
                      _divider(),
                      _ProfileInfoRow(icon: Icons.home_outlined, label: 'Địa chỉ', value: _profileAddress(user)),
                      if ((user['note'] as String? ?? '').trim().isNotEmpty) ...[
                        _divider(),
                        _ProfileInfoRow(icon: Icons.sticky_note_2_outlined, label: 'Ghi chú', value: user['note'] as String),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // ── Address book ──────────────────────
                  _AddressBookPanel(),
                  const SizedBox(height: 16),

                  // ── Privacy note ──────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: AppDeco.glassCard(),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.lock_outline_rounded, color: AppColors.accent, size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Bạn có thể sửa thông tin liên hệ và địa chỉ. Email và vai trò tài khoản được hệ thống quản lý.',
                          style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12, height: 1.5),
                        ),
                      ),
                    ]),
                  ),
                ],
              );
            },
          ),
        ],
      );

  Widget _divider() => Divider(color: AppColors.textMuted.withValues(alpha: .15), height: 24);
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: AppDeco.iconBox(AppColors.accent.withValues(alpha: .1), radius: 8),
          child: Icon(icon, color: AppColors.accent, size: 15),
        ),
        const SizedBox(width: 12),
        Expanded(
            child: Text(label, style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13))),
        const SizedBox(width: 12),
        Flexible(
            child: Text(
          value,
          textAlign: TextAlign.end,
          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
        )),
      ]);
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(Map<String, dynamic> address) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text('Xóa địa chỉ?', style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                content: Text('Xóa địa chỉ "${address['label']}"?', style: GoogleFonts.inter(color: AppColors.textSecondary)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
                  GlowButton(label: 'Xóa', onPressed: () => Navigator.pop(ctx, true), width: 80, height: 38, gradient: const LinearGradient(colors: [AppColors.error, Color(0xFFCC2200)])),
                ]));
    if (yes != true) return;
    try {
      await _auth.deleteAddress((address['id'] as num).toInt());
      if (mounted) _reload();
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: AppDeco.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text('Địa chỉ thường dùng',
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700))),
            GestureDetector(
              onTap: () => _edit(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.accent.withValues(alpha: .3)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.add_location_alt_outlined, color: AppColors.accent, size: 14),
                  const SizedBox(width: 6),
                  Text('Thêm địa chỉ', style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          FutureBuilder<List<dynamic>>(
              future: _addresses,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return LinearProgressIndicator(backgroundColor: AppColors.textMuted.withValues(alpha: .2), color: AppColors.accent);
                }
                if (snapshot.hasError) {
                  return Text('Không tải được danh sách địa chỉ.', style: GoogleFonts.inter(color: AppColors.textMuted));
                }
                final values = snapshot.data ?? [];
                if (values.isEmpty) {
                  return Text('Chưa lưu địa chỉ nào.', style: GoogleFonts.inter(color: AppColors.textMuted));
                }
                return Column(
                    children: values.map((raw) {
                  final row = raw as Map<String, dynamic>;
                  final isDefault = row['isDefault'] == true || row['isDefault'] == 1;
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: AppDeco.iconBox(
                                isDefault
                                    ? AppColors.accent.withValues(alpha: .15)
                                    : AppColors.textMuted.withValues(alpha: .1),
                                radius: 10),
                            child: Icon(isDefault ? Icons.home_rounded : Icons.location_on_outlined,
                                color: isDefault ? AppColors.accent : AppColors.textMuted, size: 18),
                          ),
                          title: Text(
                              '${row['label']}${isDefault ? ' · Mặc định' : ''}',
                              style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13)),
                          subtitle: Text(
                              '${row['contactName']} · ${row['contactPhone']}\n${row['addressLine']}, ${row['ward'] ?? ''}, ${row['city']}',
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 11)),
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
                                    await _auth.setDefaultAddress((row['id'] as num).toInt());
                                    if (mounted) _reload();
                                  } on AuthException catch (e) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                                  }
                                }
                              },
                              itemBuilder: (_) => [
                                    if (!isDefault)
                                      PopupMenuItem(
                                          value: 'default',
                                          child: Text('Đặt làm mặc định', style: GoogleFonts.inter(color: AppColors.textPrimary))),
                                    PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa', style: GoogleFonts.inter(color: AppColors.textPrimary))),
                                    PopupMenuItem(value: 'delete', child: Text('Xóa', style: GoogleFonts.inter(color: AppColors.error))),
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
    'label': TextEditingController(text: widget.address?['label'] as String? ?? 'Nhà'),
    'contactName': TextEditingController(text: widget.address?['contactName'] as String? ?? ''),
    'contactPhone': TextEditingController(text: widget.address?['contactPhone'] as String? ?? ''),
    'addressLine': TextEditingController(text: widget.address?['addressLine'] as String? ?? ''),
    'ward': TextEditingController(text: widget.address?['ward'] as String? ?? ''),
    'district': TextEditingController(text: widget.address?['district'] as String? ?? ''),
    'city': TextEditingController(text: widget.address?['city'] as String? ?? ''),
    'note': TextEditingController(text: widget.address?['note'] as String? ?? ''),
  };
  bool isDefault = false;

  @override
  void initState() {
    super.initState();
    isDefault = widget.address?['isDefault'] == true || widget.address?['isDefault'] == 1;
  }

  @override
  void dispose() {
    for (final f in fields.values) { f.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.address == null ? 'Thêm địa chỉ' : 'Sửa địa chỉ',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ...fields.entries.map((entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: entry.value,
                      maxLength: entry.key == 'note' ? 500 : null,
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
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
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13)),
                  activeColor: AppColors.accent,
                  onChanged: (v) => setState(() => isDefault = v)),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
          GlowButton(
            label: 'Lưu địa chỉ',
            onPressed: () {
              if (fields.entries
                  .where((e) => !['district', 'note'].contains(e.key))
                  .any((e) => e.value.text.trim().isEmpty)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập đủ thông tin địa chỉ.')));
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
  late final _name = TextEditingController(text: widget.user['fullName'] as String? ?? '');
  late final _phone = TextEditingController(text: widget.user['phone'] as String? ?? '');
  late final _address = TextEditingController(text: widget.user['addressLine'] as String? ?? '');
  late final _ward = TextEditingController(text: widget.user['ward'] as String? ?? '');
  late final _city = TextEditingController(text: widget.user['city'] as String? ?? '');
  late final _note = TextEditingController(text: widget.user['note'] as String? ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose(); _phone.dispose(); _address.dispose();
    _ward.dispose(); _city.dispose(); _note.dispose();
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
              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('Cập nhật thông tin liên hệ và địa chỉ.',
              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
        ]),
        content: SizedBox(
          width: 500,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .58),
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...[
                      (_name, 'Họ và tên', Icons.person_outline_rounded, (String? v) => v == null || v.trim().isEmpty ? 'Nhập họ tên.' : null),
                      (_phone, 'Số điện thoại', Icons.phone_outlined, (String? v) => v == null || !RegExp(r'^[+0-9() .-]{8,24}$').hasMatch(v.trim()) ? 'Số điện thoại chưa hợp lệ.' : null),
                      (_address, 'Địa chỉ chi tiết', Icons.home_outlined, (String? v) => v == null || v.trim().isEmpty ? 'Nhập địa chỉ.' : null),
                      (_ward, 'Phường/xã', Icons.location_on_outlined, null),
                      (_city, 'Tỉnh/thành phố', Icons.map_outlined, (String? v) => v == null || v.trim().isEmpty ? 'Nhập tỉnh/thành phố.' : null),
                    ].map((t) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TextFormField(
                          controller: t.$1,
                          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
                          decoration: InputDecoration(
                              labelText: t.$2, prefixIcon: Icon(t.$3)),
                          validator: t.$4,
                        ))),
                    TextFormField(
                      controller: _note,
                      maxLength: 500,
                      maxLines: 3,
                      style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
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
            child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary)),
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
