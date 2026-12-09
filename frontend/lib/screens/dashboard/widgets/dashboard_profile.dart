part of '../dashboard_screen.dart';

const _profilePanelColor = Color(0xFF142238);
const _profileOutline = Color(0xFF2B3D58);
const _profileLabel = Color(0xFFACBBD1);

BoxDecoration _profilePanel({bool identity = false}) => BoxDecoration(
      color: _profilePanelColor,
      gradient: identity
          ? const LinearGradient(
              colors: [Color(0xFF163650), _profilePanelColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      border: Border.all(color: _profileOutline),
      borderRadius: BorderRadius.circular(16),
    );

class _ProfileView extends StatelessWidget {
  const _ProfileView({required this.future, required this.onRefresh});
  final Future<Map<String, dynamic>> future;
  final VoidCallback onRefresh;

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
                    const Text('Thông tin liên hệ',
                        style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    for (final (index, field) in fields.indexed) ...[
                      if (index > 0)
                        const Divider(height: 1, color: _profileOutline),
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
                                        style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                        )),
                                    const SizedBox(height: 4),
                                    Text(_roleName(role),
                                        style: const TextStyle(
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
                    if (size.maxWidth >= 680) {
                      return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: contact),
                            const SizedBox(width: 14),
                            Expanded(child: _AddressBookPanel()),
                          ]);
                    }
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          contact,
                          const SizedBox(height: 14),
                          _AddressBookPanel(),
                        ]);
                  }),
                ]);
          },
        ),
      );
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
                    style: const TextStyle(color: _profileLabel, fontSize: 12)),
                const SizedBox(height: 4),
                Text(value.trim().isEmpty ? 'Chưa cập nhật' : value,
                    style: const TextStyle(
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
            const Text('Địa chỉ thường dùng',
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
                return const Text('Không tải được danh sách địa chỉ.',
                    style: TextStyle(color: _profileLabel));
              }
              final values = snapshot.data ?? [];
              if (values.isEmpty) {
                return const Text('Chưa có địa chỉ đã lưu.',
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
