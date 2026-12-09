part of '../dashboard_screen.dart';

// ─── Driver Vehicle Form ──────────────────────────────────────────────────────
class _DriverVehicleForm {
  _DriverVehicleForm({required this.onSaved});
  final VoidCallback onSaved;

  Future<void> show(BuildContext context, {Map<String, dynamic>? vehicle}) async {
    final type = TextEditingController(text: vehicle?['vehicleType'] as String? ?? 'motorbike');
    final plate = TextEditingController(text: vehicle?['plateNumber'] as String? ?? '');
    final brand = TextEditingController(text: vehicle?['brand'] as String? ?? '');
    final model = TextEditingController(text: vehicle?['model'] as String? ?? '');
    final year = TextEditingController(text: vehicle?['year']?.toString() ?? '');
    final registration = TextEditingController(text: vehicle?['registrationNumber'] as String? ?? '');
    final weight = TextEditingController(text: vehicle?['maxWeightKg']?.toString() ?? '');

    final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(vehicle == null ? 'Đăng ký phương tiện' : 'Cập nhật phương tiện',
                    style: GoogleFonts.inter(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                content: SizedBox(
                    width: 440,
                    child: SingleChildScrollView(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          value: type.text,
                          dropdownColor: AppColors.surfaceElevated,
                          style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                          decoration: const InputDecoration(labelText: 'Loại xe'),
                          items: const [
                            DropdownMenuItem(value: 'motorbike', child: Text('Xe máy')),
                            DropdownMenuItem(value: 'car', child: Text('Ô tô')),
                            DropdownMenuItem(value: 'van', child: Text('Xe van')),
                            DropdownMenuItem(value: 'truck', child: Text('Xe tải')),
                            DropdownMenuItem(value: 'other', child: Text('Khác')),
                          ],
                          onChanged: (v) { if (v != null) type.text = v; }),
                      ...[plate, brand, model, year, registration, weight].asMap().entries.map((e) =>
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextField(
                            controller: e.value,
                            style: GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 13),
                            keyboardType: (e.key >= 3) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                            decoration: InputDecoration(
                              labelText: ['Biển số xe', 'Hãng xe', 'Dòng xe', 'Năm sản xuất', 'Số đăng ký xe', 'Tải trọng tối đa (kg)'][e.key],
                            ),
                          ),
                        )),
                    ]))),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary))),
                  GlowButton(
                    label: vehicle == null ? 'Gửi duyệt' : 'Lưu & gửi duyệt',
                    onPressed: () async {
                      if (plate.text.trim().isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Nhập biển số xe.')));
                        return;
                      }
                      try {
                        final payload = {
                          'vehicleType': type.text,
                          'plateNumber': plate.text.trim(),
                          'brand': brand.text.trim(),
                          'model': model.text.trim(),
                          'year': year.text.trim().isEmpty ? null : int.tryParse(year.text.trim()),
                          'registrationNumber': registration.text.trim(),
                          'maxWeightKg': weight.text.trim().isEmpty ? null : double.tryParse(weight.text.trim()),
                        };
                        if (vehicle == null) {
                          await AuthService().registerVehicle(payload);
                        } else {
                          await AuthService().updateVehicle((vehicle['id'] as num).toInt(), payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on AuthException catch (e) {
                        if (ctx.mounted)
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
                    width: 140,
                    height: 42,
                  ),
                ]));

    type.dispose(); plate.dispose(); brand.dispose(); model.dispose();
    year.dispose(); registration.dispose(); weight.dispose();
    if (result == true) onSaved();
  }
}
