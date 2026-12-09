import 'package:flutter/material.dart';

import '../../services/location_service.dart';
import '../../theme/app_theme.dart';

String _foldVietnamese(String input) {
  const map = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };
  final lower = input.toLowerCase();
  final buf = StringBuffer();
  for (var i = 0; i < lower.length; i++) {
    final ch = lower[i];
    buf.write(map[ch] ?? ch);
  }
  return buf.toString();
}

Future<LocationOption?> _showSearchableOptionDialog(
  BuildContext context, {
  required String title,
  required List<LocationOption> options,
  LocationOption? selected,
}) {
  return showDialog<LocationOption>(
    context: context,
    builder: (dialogContext) {
      var query = '';
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final foldedQuery = _foldVietnamese(query.trim());
          final filtered = foldedQuery.isEmpty
              ? options
              : options
                  .where((o) => _foldVietnamese(o.name).contains(foldedQuery))
                  .toList(growable: false);
          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 400,
              height: 400,
              child: Column(
                children: [
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Gõ để tìm nhanh (không cần dấu)...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (value) => setDialogState(() => query = value),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('Không tìm thấy kết quả phù hợp.'))
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final item = filtered[index];
                              final isSelected = item.code == selected?.code;
                              return ListTile(
                                dense: true,
                                title: Text(
                                  item.name,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? AppColors.accent
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(Icons.check_rounded,
                                        color: AppColors.accent, size: 18)
                                    : null,
                                onTap: () => Navigator.of(dialogContext).pop(item),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Đóng'),
              ),
            ],
          );
        },
      );
    },
  );
}

class PlaceSearchDialog extends StatefulWidget {
  const PlaceSearchDialog({
    super.key,
    required this.title,
    this.initialQuery = '',
  });

  final String title;
  final String initialQuery;

  @override
  State<PlaceSearchDialog> createState() => _PlaceSearchDialogState();
}

class _PlaceSearchDialogState extends State<PlaceSearchDialog> {
  final _locations = LocationService();
  late final _queryCtrl = TextEditingController(text: widget.initialQuery);
  List<PlaceSuggestion> _results = const [];
  bool _loading = false;
  String? _error;
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    if (_queryCtrl.text.trim().length >= 2) {
      _search();
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.length < 2) {
      setState(() {
        _error = 'Nhập ít nhất 2 ký tự để tìm địa điểm.';
        _results = const [];
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _searched = true;
    });
    try {
      final items = await _locations.searchPlaces(q);
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        height: 400,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryCtrl,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                      hintText: 'VD: Chợ Bến Thành, Ba Tri, Thủ Dầu Một...',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _search,
                  child: const Text('Tìm'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loading)
              const LinearProgressIndicator()
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12.5),
                ),
              ),
            Expanded(
              child: !_searched
                  ? const Center(
                      child: Text(
                        'Nhập tên đường, địa danh hoặc khu vực rồi bấm "Tìm" để điền nhanh địa chỉ & tọa độ.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 13),
                      ),
                    )
                  : _results.isEmpty && !_loading
                      ? const Center(
                          child: Text(
                            'Không tìm thấy địa điểm phù hợp.\nHãy thử từ khóa ngắn gọn hơn (VD: tên xã/phường, tỉnh).',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 13),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _results.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final place = _results[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.location_on_rounded,
                                  color: AppColors.accent, size: 20),
                              title: Text(
                                place.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: place.subtitle.isNotEmpty
                                  ? Text(
                                      place.subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    )
                                  : null,
                              onTap: () => Navigator.of(context).pop(place),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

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
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final picked = await _showSearchableOptionDialog(
              context,
              title: 'Chọn $label',
              options: options,
              selected: selected,
            );
            if (picked != null) onSelected(picked);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              suffixIcon: const Icon(Icons.search_rounded,
                  color: AppColors.accent, size: 20),
            ),
            child: Text(
              selected?.name ?? 'Nhấn để tìm & chọn ${label.toLowerCase()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected != null
                    ? AppColors.textPrimary
                    : AppColors.textMuted,
                fontSize: 14,
              ),
            ),
          ),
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
