part of '../dashboard_screen.dart';

// ─── Quote Dialog ─────────────────────────────────────────────────────────────
class _QuoteDialog extends StatefulWidget {
  const _QuoteDialog();
  @override
  State<_QuoteDialog> createState() => _QuoteDialogState();
}

class _QuoteDialogState extends State<_QuoteDialog> {
  final _auth = AuthService();
  final _city = TextEditingController();
  final _weight = TextEditingController(text: '1');
  final _description = TextEditingController();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _discount = TextEditingController();
  List<dynamic> _services = [];
  List<dynamic> _addresses = [];
  int? _serviceId;
  int? _pickupAddressId;
  int? _deliveryAddressId;
  Map<String, dynamic>? _quote;
  bool _loadingServices = false;
  bool _loadingAddresses = false;
  bool _quoting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  @override
  void dispose() {
    for (final c in [
      _city, _weight, _description, _length, _width, _height, _discount
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    setState(() { _loadingAddresses = true; _error = null; });
    try {
      final addresses = await _auth.addresses();
      if (!mounted) return;
      setState(() {
        _addresses = addresses;
        _pickupAddressId = addresses.isEmpty ? null : (addresses.first['id'] as num).toInt();
        _deliveryAddressId = addresses.isEmpty ? null : (addresses.first['id'] as num).toInt();
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingAddresses = false);
    }
  }

  Future<void> _loadServices() async {
    final weight = double.tryParse(_weight.text.trim());
    if (_city.text.trim().isEmpty || weight == null || weight <= 0) {
      setState(() => _error = 'Nhập tỉnh/thành và khối lượng hợp lệ trước.');
      return;
    }
    setState(() { _loadingServices = true; _error = null; _quote = null; });
    try {
      final services = await _auth.deliveryServices(_city.text, weight);
      if (!mounted) return;
      setState(() {
        _services = services;
        _serviceId = services.isEmpty ? null : (services.first['id'] as num).toInt();
        if (services.isEmpty)
          _error = 'Chưa có dịch vụ phù hợp tại khu vực này.';
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingServices = false);
    }
  }

  Future<void> _calculate() async {
    if (_serviceId == null) { setState(() => _error = 'Hãy tìm và chọn dịch vụ trước.'); return; }
    if (_pickupAddressId == null || _deliveryAddressId == null) { setState(() => _error = 'Chọn địa chỉ lấy và giao hàng.'); return; }
    final weight = double.tryParse(_weight.text.trim());
    if (weight == null || _description.text.trim().length < 2) {
      setState(() => _error = 'Nhập mô tả hàng hóa và khối lượng hợp lệ.'); return;
    }
    final dims = [_length.text.trim(), _width.text.trim(), _height.text.trim()];
    if (dims.any((e) => e.isNotEmpty) && dims.any((e) => e.isEmpty)) {
      setState(() => _error = 'Nếu nhập kích thước, cần nhập đủ dài, rộng và cao.'); return;
    }
    setState(() { _quoting = true; _error = null; });
    try {
      final quote = await _auth.quoteDelivery({
        'serviceId': _serviceId,
        'city': _city.text.trim(),
        'pickupAddressId': _pickupAddressId,
        'deliveryAddressId': _deliveryAddressId,
        'package': {
          'description': _description.text.trim(),
          'weightKg': weight,
          if (dims.every((e) => e.isNotEmpty)) 'lengthCm': double.tryParse(dims[0]),
          if (dims.every((e) => e.isNotEmpty)) 'widthCm': double.tryParse(dims[1]),
          if (dims.every((e) => e.isNotEmpty)) 'heightCm': double.tryParse(dims[2]),
        },
        if (_discount.text.trim().isNotEmpty) 'discountCode': _discount.text.trim(),
      });
      if (mounted) setState(() => _quote = quote);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Widget _field(TextEditingController c, String label, {bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
          decoration: InputDecoration(labelText: label, isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Ước tính giá giao hàng',
            style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 540,
          height: 580,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Khu vực & hàng hóa',
                  style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
              const SizedBox(height: 10),
              _field(_city, 'Tỉnh/thành lấy hàng'),
              _field(_description, 'Mô tả / loại hàng'),
              _field(_weight, 'Khối lượng (kg)', number: true),
              Row(children: [
                Expanded(child: _field(_length, 'Dài (cm)', number: true)),
                const SizedBox(width: 8),
                Expanded(child: _field(_width, 'Rộng (cm)', number: true)),
                const SizedBox(width: 8),
                Expanded(child: _field(_height, 'Cao (cm)', number: true)),
              ]),
              _field(_discount, 'Mã giảm giá (nếu có)'),
              GlowButton(
                label: _loadingServices ? 'Đang tìm dịch vụ...' : 'Tìm dịch vụ phù hợp',
                icon: Icons.search_rounded,
                onPressed: _loadingServices ? null : _loadServices,
                isLoading: _loadingServices,
                height: 46,
              ),
              if (_services.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _serviceId,
                  dropdownColor: AppColors.surfaceElevated,
                  style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Chọn dịch vụ', isDense: true),
                  items: _services.map((raw) {
                    final s = raw as Map<String, dynamic>;
                    return DropdownMenuItem<int>(
                      value: (s['id'] as num).toInt(),
                      child: Text('${s['serviceType']} · ${s['baseFee']} đ · ${s['estimatedHours']} giờ'),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _serviceId = v),
                ),
                const SizedBox(height: 14),
                Text('Địa chỉ giao nhận',
                    style: GoogleFonts.inter(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
                const SizedBox(height: 8),
                if (_loadingAddresses)
                  const Center(child: CircularProgressIndicator(color: AppColors.accent))
                else if (_addresses.isEmpty)
                  Text('Chưa có địa chỉ. Thêm địa chỉ trong hồ sơ.',
                      style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 12))
                else ...[
                  DropdownButtonFormField<int>(
                    value: _pickupAddressId,
                    dropdownColor: AppColors.surfaceElevated,
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Lấy hàng', isDense: true),
                    items: _addresses.map((raw) {
                      final addr = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(
                        value: (addr['id'] as num).toInt(),
                        child: Text(addr['address_line'] as String? ?? 'Địa chỉ'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _pickupAddressId = v),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    value: _deliveryAddressId,
                    dropdownColor: AppColors.surfaceElevated,
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Giao hàng', isDense: true),
                    items: _addresses.map((raw) {
                      final addr = raw as Map<String, dynamic>;
                      return DropdownMenuItem<int>(
                        value: (addr['id'] as num).toInt(),
                        child: Text(addr['address_line'] as String? ?? 'Địa chỉ'),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _deliveryAddressId = v),
                  ),
                  const SizedBox(height: 10),
                  GlowButton(
                    label: _quoting ? 'Đang tính...' : 'Tính giá dự kiến',
                    icon: Icons.calculate_outlined,
                    onPressed: _quoting ? null : _calculate,
                    isLoading: _quoting,
                    height: 46,
                  ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_error!, style: GoogleFonts.inter(color: AppColors.error, fontSize: 12)),
                ),
              ],
              if (_quote != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppDeco.glassCard(),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      '${_quote!['quotedAmount']} đ',
                      style: GoogleFonts.inter(
                        color: AppColors.accent,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Mã báo giá ${_quote!['quoteId']} · hết hạn sau 15 phút',
                      style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    Divider(color: AppColors.textMuted.withValues(alpha: .2)),
                    ...(_quote!['breakdown'] as Map<String, dynamic>).entries.map((e) =>
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Expanded(child: Text(_feeLabel(e.key),
                              style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12))),
                          Text('${e.value} đ',
                              style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 12)),
                        ]),
                      )),
                    if ((_quote!['notice'] as String? ?? '').isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(_quote!['notice'] as String,
                          style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 11)),
                    ],
                  ]),
                ),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Đóng', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
        ],
      );
}
