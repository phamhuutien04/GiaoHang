import 'package:flutter/material.dart';

import '../../services/location_service.dart';
import '../../theme/app_theme.dart';

typedef OrderAddress = ({String fullAddress, String province});

class OrderAddressPicker extends StatefulWidget {
  const OrderAddressPicker(
      {super.key, required this.title, this.initialStreet = ''});

  final String title;
  final String initialStreet;

  @override
  State<OrderAddressPicker> createState() => _OrderAddressPickerState();
}

class _OrderAddressPickerState extends State<OrderAddressPicker> {
  final _locations = LocationService();
  final _form = GlobalKey<FormState>();
  late final _street = TextEditingController(text: widget.initialStreet);
  late Future<List<LocationOption>> _provinces = _locations.provinces();
  Future<List<LocationOption>>? _wards;
  LocationOption? _province;
  LocationOption? _ward;

  @override
  void dispose() {
    _street.dispose();
    super.dispose();
  }

  void _selectProvince(LocationOption option) {
    if (_province?.code == option.code) return;
    setState(() {
      _province = option;
      _ward = null;
      _wards = _locations.wards(option.code);
    });
  }

  void _confirm() {
    final province = _province;
    final ward = _ward;
    if (province == null || ward == null || !_form.currentState!.validate()) {
      return;
    }
    Navigator.of(context).pop<OrderAddress>((
      fullAddress: '${_street.text.trim()}, ${ward.name}, ${province.name}',
      province: province.name,
    ));
  }

  Widget _locationField({
    required String label,
    required Future<List<LocationOption>> future,
    required LocationOption? selected,
    required ValueChanged<LocationOption> onSelected,
    required VoidCallback onRetry,
  }) {
    return FutureBuilder<List<LocationOption>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đang tải ${label.toLowerCase()}…'),
                const SizedBox(height: 6),
                const LinearProgressIndicator(),
              ]);
        }
        final options = snapshot.data ?? [];
        if (options.isEmpty) {
          return Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(snapshot.hasError
                  ? 'Không tải được ${label.toLowerCase()}.'
                  : 'Chưa có dữ liệu ${label.toLowerCase()}.'),
              TextButton(onPressed: onRetry, child: const Text('Thử lại')),
            ],
          );
        }
        return DropdownButtonFormField<int>(
          key: ValueKey((label, selected?.code)),
          initialValue: selected?.code,
          isExpanded: true,
          dropdownColor: AppColors.surfaceElevated,
          menuMaxHeight: 340,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final option in options)
              DropdownMenuItem(
                  value: option.code,
                  child: Text(option.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (code) {
            if (code == null) return;
            onSelected(options.firstWhere((option) => option.code == code));
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final province = _province;
    final wards = _wards;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _locationField(
                  label: 'Tỉnh / thành phố',
                  future: _provinces,
                  selected: province,
                  onSelected: _selectProvince,
                  onRetry: () =>
                      setState(() => _provinces = _locations.provinces()),
                ),
                if (province != null && wards != null) ...[
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: ValueKey(province.code),
                    child: _locationField(
                      label: 'Phường / xã',
                      future: wards,
                      selected: _ward,
                      onSelected: (ward) => setState(() => _ward = ward),
                      onRetry: () => setState(
                          () => _wards = _locations.wards(province.code)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _street,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'Số nhà, tên đường / thôn, ấp'),
                  validator: (value) {
                    final street = value?.trim() ?? '';
                    if (street.isEmpty)
                      return 'Vui lòng nhập phần địa chỉ chi tiết.';
                    final length = street.length +
                        (_ward?.name.length ?? 0) +
                        (province?.name.length ?? 0) +
                        4;
                    return length > 255
                        ? 'Địa chỉ đầy đủ tối đa 255 ký tự.'
                        : null;
                  },
                ),
              ]),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        FilledButton(
          onPressed: province == null || _ward == null ? null : _confirm,
          child: const Text('Dùng địa chỉ này'),
        ),
      ],
    );
  }
}
