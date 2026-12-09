import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

class AdminVouchersDialog extends StatefulWidget {
  const AdminVouchersDialog({super.key});

  @override
  State<AdminVouchersDialog> createState() => _AdminVouchersDialogState();
}

class _AdminVouchersDialogState extends State<AdminVouchersDialog> {
  final _auth = AuthService();
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _percent = TextEditingController();
  final _activeOverrides = <int, bool>{};
  final _pendingToggles = <int>{};
  late var _catalog = _auth.adminPricing();
  int? _editingId;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _code.dispose();
    _percent.dispose();
    super.dispose();
  }

  void _resetForm() {
    _form.currentState?.reset();
    _editingId = null;
    _code.clear();
    _percent.clear();
  }

  double? _parsePercent(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
    final percent = double.tryParse(normalized);
    return percent != null && percent >= 0.01 && percent <= 100
        ? percent
        : null;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final percent = _parsePercent(_percent.text)!;
    final id = _editingId;
    await _mutate(
      id == null
          ? () => _auth.addDiscount({
                'code': _code.text.trim().toUpperCase(),
                'discountType': 'percent',
                'discountValue': percent,
              })
          : () => _auth.updateDiscount(id, {'discountValue': percent}),
      id == null ? 'Đã tạo voucher.' : 'Đã cập nhật tỷ lệ giảm.',
      resetForm: true,
    );
  }

  Future<void> _toggleVoucher(int id, bool active) async {
    if (_busy || _pendingToggles.contains(id)) return;
    final previous = _activeOverrides[id];
    setState(() {
      _pendingToggles.add(id);
      _activeOverrides[id] = active;
    });
    try {
      await _auth.updateDiscount(id, {'isActive': active});
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        if (previous == null) {
          _activeOverrides.remove(id);
        } else {
          _activeOverrides[id] = previous;
        }
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _pendingToggles.remove(id));
    }
  }

  Future<void> _mutate(
    Future<void> Function() action,
    String notice, {
    bool resetForm = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() {
        if (resetForm) _resetForm();
        _catalog = _auth.adminPricing();
        _notice = notice;
      });
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _voucherTile(Map<String, dynamic> voucher) {
    final id = (voucher['id'] as num).toInt();
    final code = voucher['code'].toString();
    final percent = voucher['discountType'] == 'percent';
    final enabled = _activeOverrides[id] ??
        (voucher['isActive'] == true || voucher['isActive'] == 1);
    final value = voucher['discountValue'];
    return ListTile(
      key: ValueKey(id),
      contentPadding: EdgeInsets.zero,
      title: Text(code),
      subtitle: Text('Giảm $value${percent ? '%' : ' đ'}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (percent)
            IconButton(
              tooltip: 'Chỉnh tỷ lệ giảm của $code',
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _form.currentState?.reset();
                        _editingId = id;
                        _code.text = code;
                        _percent.text = value.toString();
                        _error = null;
                        _notice = null;
                      }),
              icon: const Icon(Icons.edit_outlined),
            ),
          Switch(
            value: enabled,
            onChanged: _busy ? null : (active) => _toggleVoucher(id, active),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Voucher giảm giá'),
        scrollable: true,
        content: SizedBox(
          width: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _code,
                      enabled: !_busy && _editingId == null,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Mã voucher',
                        hintText: 'VD: GIAM15',
                      ),
                      validator: (value) {
                        final code = value?.trim() ?? '';
                        return code.isEmpty || code.length > 40
                            ? 'Nhập mã từ 1 đến 40 ký tự.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _percent,
                      enabled: !_busy,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Phần trăm giảm',
                        suffixText: '%',
                      ),
                      validator: (value) => _parsePercent(value ?? '') == null
                          ? 'Nhập từ 0,01 đến 100%, tối đa hai số thập phân.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: Text(_editingId == null
                              ? 'Tạo voucher'
                              : 'Lưu tỷ lệ giảm'),
                        ),
                        if (_editingId != null)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                      _resetForm();
                                      _error = null;
                                    }),
                            child: const Text('Hủy chỉnh sửa'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              if (_notice != null) Text(_notice!),
              const Divider(height: 28),
              Text('Voucher đã tạo',
                  style: Theme.of(context).textTheme.titleMedium),
              FutureBuilder<Map<String, dynamic>>(
                future: _catalog,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: () =>
                          setState(() => _catalog = _auth.adminPricing()),
                      child: const Text('Không tải được voucher. Thử lại'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const LinearProgressIndicator();
                  }
                  final vouchers = (snapshot.data?['discounts'] as List?)
                          ?.whereType<Map<String, dynamic>>() ??
                      const <Map<String, dynamic>>[];
                  if (vouchers.isEmpty) return const Text('Chưa có voucher.');
                  return Column(children: vouchers.map(_voucherTile).toList());
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Đóng'),
          ),
        ],
      );
}
