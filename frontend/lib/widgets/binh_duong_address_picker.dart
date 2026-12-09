import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../data/binh_duong_districts.dart';

class BinhDuongAddressPicker extends StatefulWidget {
  const BinhDuongAddressPicker({
    super.key,
    required this.label,
    required this.onAddressChanged,
    this.initialDistrict,
    this.initialWard,
    this.initialHouseNumber,
  });

  final String label;
  final Function(String fullAddress, String? district, String? ward, String? houseNumber) onAddressChanged;
  final String? initialDistrict;
  final String? initialWard;
  final String? initialHouseNumber;

  @override
  State<BinhDuongAddressPicker> createState() => _BinhDuongAddressPickerState();
}

class _BinhDuongAddressPickerState extends State<BinhDuongAddressPicker> {
  String? selectedDistrict;
  String? selectedWard;
  final houseNumberCtrl = TextEditingController();
  List<String> wards = [];

  @override
  void initState() {
    super.initState();
    selectedDistrict = widget.initialDistrict;
    selectedWard = widget.initialWard;
    houseNumberCtrl.text = widget.initialHouseNumber ?? '';
    
    if (selectedDistrict != null) {
      wards = BinhDuongData.getWards(selectedDistrict!);
    }
    
    _notifyParent();
  }

  @override
  void dispose() {
    houseNumberCtrl.dispose();
    super.dispose();
  }

  void _onDistrictChanged(String? newDistrict) {
    setState(() {
      selectedDistrict = newDistrict;
      selectedWard = null; // Reset ward when district changes
      wards = newDistrict != null ? BinhDuongData.getWards(newDistrict) : [];
    });
    _notifyParent();
  }

  void _onWardChanged(String? newWard) {
    setState(() {
      selectedWard = newWard;
    });
    _notifyParent();
  }

  void _onHouseNumberChanged() {
    _notifyParent();
  }

  void _notifyParent() {
    final houseNum = houseNumberCtrl.text.trim();
    if (houseNum.isNotEmpty && selectedWard != null && selectedDistrict != null) {
      final fullAddress = BinhDuongData.formatAddress(houseNum, selectedWard!, selectedDistrict!);
      widget.onAddressChanged(fullAddress, selectedDistrict, selectedWard, houseNum);
    } else {
      widget.onAddressChanged('', selectedDistrict, selectedWard, houseNum.isEmpty ? null : houseNum);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasCompleteAddress = selectedDistrict != null && 
                                selectedWard != null && 
                                houseNumberCtrl.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppGradients.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                color: AppColors.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // District Dropdown
          Text(
            'Quận / Huyện',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.textMuted.withValues(alpha: 0.2),
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedDistrict,
                isExpanded: true,
                hint: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Chọn Quận/Huyện',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                  ),
                ),
                dropdownColor: AppColors.surfaceElevated,
                icon: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(Icons.expand_more, color: AppColors.textMuted),
                ),
                items: BinhDuongData.getDistrictNames().map((district) {
                  return DropdownMenuItem(
                    value: district,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        district,
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: _onDistrictChanged,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Ward Dropdown
          Text(
            'Phường / Xã',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.textMuted.withValues(alpha: 0.2),
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedWard,
                isExpanded: true,
                hint: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    selectedDistrict == null 
                        ? 'Chọn Quận/Huyện trước' 
                        : 'Chọn Phường/Xã',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                  ),
                ),
                dropdownColor: AppColors.surfaceElevated,
                icon: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(Icons.expand_more, color: AppColors.textMuted),
                ),
                items: wards.map((ward) {
                  return DropdownMenuItem(
                    value: ward,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        ward,
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: selectedDistrict == null ? null : _onWardChanged,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // House Number Input
          Text(
            'Số nhà / Tên đường',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: houseNumberCtrl,
            onChanged: (_) => _onHouseNumberChanged(),
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: 'VD: 54D An Sơn 25',
              hintStyle: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontSize: 14,
              ),
              filled: true,
              fillColor: AppColors.surfaceElevated,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.textMuted.withValues(alpha: 0.2),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.textMuted.withValues(alpha: 0.2),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: AppColors.accent,
                  width: 2,
                ),
              ),
            ),
          ),

          // Full Address Preview
          if (hasCompleteAddress) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    color: AppColors.accent,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      BinhDuongData.formatAddress(
                        houseNumberCtrl.text.trim(),
                        selectedWard!,
                        selectedDistrict!,
                      ),
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
