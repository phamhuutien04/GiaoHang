import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

typedef ProofPhotoResult = ({String base64DataUrl, String? note});

Future<ProofPhotoResult?> showProofPhotoDialog(
  BuildContext context, {
  required bool isPickup,
  bool isFood = false,
  bool isBombReport = false,
  bool isMissedCallReturn = false,
  bool isReturnComplete = false,
  String? orderCode,
  String? driverName,
  String? address,
  double? latitude,
  double? longitude,
}) {
  return showDialog<ProofPhotoResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ProofPhotoDialog(
      isPickup: isPickup,
      isFood: isFood,
      isBombReport: isBombReport,
      isMissedCallReturn: isMissedCallReturn,
      isReturnComplete: isReturnComplete,
      orderCode: orderCode,
      driverName: driverName,
      address: address,
      latitude: latitude,
      longitude: longitude,
    ),
  );
}

class _ProofPhotoDialog extends StatefulWidget {
  const _ProofPhotoDialog({
    required this.isPickup,
    this.isFood = false,
    this.isBombReport = false,
    this.isMissedCallReturn = false,
    this.isReturnComplete = false,
    this.orderCode,
    this.driverName,
    this.address,
    this.latitude,
    this.longitude,
  });

  final bool isPickup;
  final bool isFood;
  final bool isBombReport;
  final bool isMissedCallReturn;
  final bool isReturnComplete;
  final String? orderCode;
  final String? driverName;
  final String? address;
  final double? latitude;
  final double? longitude;

  @override
  State<_ProofPhotoDialog> createState() => _ProofPhotoDialogState();
}

class _ProofPhotoDialogState extends State<_ProofPhotoDialog> {
  final _picker = ImagePicker();
  final _noteCtrl = TextEditingController();
  Uint8List? _bytes;
  String _mime = 'image/png';
  bool _picking = false;
  String? _error;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  String _formatDateTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}  •  ${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  Future<Uint8List> _stampWatermark(Uint8List rawBytes) async {
    final src = await _decodeImage(rawBytes);
    try {
      const maxDim = 960.0;
      final srcW = src.width.toDouble();
      final srcH = src.height.toDouble();
      final scale = math.min(1.0, maxDim / math.max(srcW, srcH));
      final w = math.max(320, (srcW * scale).round());
      final h = math.max(240, (srcH * scale).round());
      final width = w.toDouble();
      final height = h.toDouble();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

      // Solid dark base in case source image has transparency
      canvas.drawRect(
        Rect.fromLTWH(0, 0, width, height),
        Paint()..color = const Color(0xFF0B1626),
      );

      // Draw source photo
      canvas.drawImageRect(
        src,
        Rect.fromLTWH(0, 0, srcW, srcH),
        Rect.fromLTWH(0, 0, width, height),
        Paint()..filterQuality = FilterQuality.medium,
      );

      final now = DateTime.now();
      final accent = (widget.isBombReport || widget.isMissedCallReturn)
          ? const Color(0xFFFF5252)
          : (widget.isReturnComplete
              ? const Color(0xFFFFB020)
              : (widget.isPickup
                  ? const Color(0xFF00D4FF)
                  : const Color(0xFF10E89A)));
      final stageTitle = widget.isBombReport
          ? 'MINH CHỨNG BOM ĐƠN (3 CUỘC GỌI / 10P)'
          : (widget.isMissedCallReturn
              ? 'MINH CHỨNG 3 CUỘC GỌI NHỠ / 10P'
              : (widget.isReturnComplete
                  ? 'MINH CHỨNG TRẢ HÀNG'
                  : (widget.isPickup
                      ? (widget.isFood
                          ? 'MINH CHỨNG LẤY MÓN'
                          : 'MINH CHỨNG LẤY HÀNG')
                      : (widget.isFood
                          ? 'MINH CHỨNG GIAO MÓN'
                          : 'MINH CHỨNG GIAO HÀNG'))));
      final codeText = (widget.orderCode ?? '').trim();
      final headerLine =
          codeText.isNotEmpty ? '$stageTitle  •  $codeText' : stageTitle;
      final timeLine = _formatDateTime(now);
      final driverText = (widget.driverName ?? '').trim();
      final addressText = (widget.address ?? '').trim();
      final hasGps = widget.latitude != null && widget.longitude != null;
      final gpsLine = hasGps
          ? 'GPS: ${widget.latitude!.toStringAsFixed(6)}, ${widget.longitude!.toStringAsFixed(6)}'
          : null;

      final pad = (width * 0.032).clamp(12.0, 26.0);
      final titleSize = (width * 0.025).clamp(11.0, 20.0);
      final timeSize = (width * 0.030).clamp(13.0, 24.0);
      final bodySize = (width * 0.021).clamp(10.0, 17.0);
      final textMaxWidth = width - pad * 2 - 14;

      TextPainter makePainter(
        String text, {
        required double fontSize,
        required Color color,
        FontWeight fontWeight = FontWeight.w600,
        int maxLines = 1,
      }) {
        return TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: fontWeight,
              height: 1.28,
              shadows: const [
                Shadow(
                  color: Color(0xCC000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
          maxLines: maxLines,
          ellipsis: '…',
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: textMaxWidth);
      }

      final painters = <TextPainter>[
        makePainter(headerLine,
            fontSize: titleSize, color: accent, fontWeight: FontWeight.w800),
        makePainter(timeLine,
            fontSize: timeSize,
            color: Colors.white,
            fontWeight: FontWeight.w900),
        if (driverText.isNotEmpty)
          makePainter('Tài xế: $driverText',
              fontSize: bodySize, color: const Color(0xFFEAF4FF)),
        if (addressText.isNotEmpty)
          makePainter('Vị trí: $addressText',
              fontSize: bodySize,
              color: const Color(0xFFEAF4FF),
              maxLines: 2),
        if (gpsLine != null)
          makePainter(gpsLine,
              fontSize: bodySize * 0.92, color: const Color(0xFFB8D4EC)),
      ];

      final lineGap = (width * 0.008).clamp(3.0, 7.0);
      var contentHeight = 0.0;
      for (var i = 0; i < painters.length; i++) {
        contentHeight += painters[i].height;
        if (i < painters.length - 1) contentHeight += lineGap;
      }

      final boxHeight = contentHeight + pad * 1.4;
      final boxTop = height - boxHeight;

      // Translucent dark gradient backdrop at bottom of photo
      final bgRect = Rect.fromLTWH(0, boxTop - pad, width, boxHeight + pad);
      canvas.drawRect(
        bgRect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, bgRect.top),
            Offset(0, bgRect.bottom),
            [
              const Color(0x00071220),
              const Color(0xC8071220),
              const Color(0xE8071220),
            ],
            const [0.0, 0.28, 1.0],
          ),
      );

      // Vertical accent bar on the left
      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad, boxTop + pad * 0.6, 5.0, contentHeight),
        const Radius.circular(3),
      );
      canvas.drawRRect(barRect, Paint()..color = accent);

      // Paint watermark lines
      var y = boxTop + pad * 0.6;
      final textX = pad + 14;
      for (final tp in painters) {
        tp.paint(canvas, Offset(textX, y));
        y += tp.height + lineGap;
      }

      // Small verified badge top-right (ASCII text + vector checkmark)
      final badgeTp = makePainter(
        'SHIPMATCH AI',
        fontSize: (width * 0.019).clamp(9.5, 15.0),
        color: Colors.white,
        fontWeight: FontWeight.w800,
      );
      final checkSize = badgeTp.height * 0.8;
      final badgeWidth = badgeTp.width + checkSize + 20;
      final badgeHeight = badgeTp.height + 8;
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          width - badgeWidth - pad,
          pad * 0.8,
          badgeWidth,
          badgeHeight,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(badgeRect, Paint()..color = const Color(0xAA071220));
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..color = accent.withValues(alpha: .75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      badgeTp.paint(canvas, Offset(badgeRect.left + 8, badgeRect.top + 4));
      final cx = badgeRect.right - checkSize - 6;
      final cy = badgeRect.top + badgeHeight / 2;
      final checkPath = Path()
        ..moveTo(cx, cy)
        ..lineTo(cx + checkSize * 0.35, cy + checkSize * 0.35)
        ..lineTo(cx + checkSize, cy - checkSize * 0.35);
      canvas.drawPath(
        checkPath,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      final picture = recorder.endRecording();
      final outImage = await picture.toImage(w, h);
      try {
        final byteData =
            await outImage.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) return rawBytes;
        return byteData.buffer.asUint8List();
      } finally {
        outImage.dispose();
      }
    } finally {
      src.dispose();
    }
  }

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (file == null) return;
      final rawBytes = await file.readAsBytes();
      if (rawBytes.isEmpty) {
        if (mounted) setState(() => _error = 'Không đọc được dữ liệu ảnh.');
        return;
      }
      Uint8List finalBytes = rawBytes;
      String finalMime = 'image/jpeg';
      try {
        final stamped = await _stampWatermark(rawBytes);
        if (stamped.length <= 5 * 1024 * 1024) {
          finalBytes = stamped;
          finalMime = 'image/png';
        }
      } catch (_) {
        // Fallback to original image if decoding fails.
      }
      if (finalBytes.length > 5 * 1024 * 1024) {
        if (mounted) {
          setState(
              () => _error = 'Ảnh vượt quá 5MB, vui lòng chụp/chọn ảnh nhỏ hơn.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          _bytes = finalBytes;
          _mime = finalMime;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Không thể mở camera/ảnh. Thử chọn ảnh từ thiết bị.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _confirm() {
    final bytes = _bytes;
    if (bytes == null) return;
    final dataUrl = 'data:$_mime;base64,${base64Encode(bytes)}';
    final note = _noteCtrl.text.trim();
    Navigator.pop(
      context,
      (base64DataUrl: dataUrl, note: note.isEmpty ? null : note),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isBombReport
        ? 'Báo khách bom đơn đồ ăn'
        : (widget.isMissedCallReturn
            ? 'Minh chứng 3 cuộc gọi nhỡ (10 phút)'
            : (widget.isReturnComplete
                ? 'Chụp minh chứng trả hàng'
                : (widget.isPickup
                    ? (widget.isFood
                        ? 'Chụp minh chứng lấy món'
                        : 'Chụp minh chứng lấy hàng')
                    : (widget.isFood
                        ? 'Chụp minh chứng giao món'
                        : 'Chụp minh chứng giao hàng'))));
    final subtitle = widget.isBombReport
        ? 'Tải ảnh chụp nhật ký gọi khách 3 lần trong vòng 10 phút. Ảnh sẽ tự động đóng dấu tên shipper, ngày giờ và vị trí.'
        : (widget.isMissedCallReturn
            ? 'Tải ảnh chụp nhật ký gọi người nhận 3 lần trong 10 phút. Ảnh sẽ tự đóng dấu thông tin, sau đó quay về điểm lấy ban đầu để trả hàng.'
            : (widget.isReturnComplete
                ? 'Chụp ảnh bàn giao trả hàng lại cho người gửi. Ảnh sẽ tự đóng dấu thông tin và hệ thống cộng tiền vào ví sau khi xác nhận.'
                : (widget.isPickup
                    ? (widget.isFood
                        ? 'Ảnh sẽ tự động đóng dấu tên shipper, ngày giờ và địa chỉ quán.'
                        : 'Ảnh sẽ tự động đóng dấu tên tài xế, ngày giờ và vị trí lấy hàng.')
                    : (widget.isFood
                        ? 'Ảnh sẽ tự động đóng dấu tên shipper, ngày giờ và vị trí giao món.'
                        : 'Ảnh sẽ tự động đóng dấu tên tài xế, ngày giờ và vị trí giao hàng.'))));
    final confirmLabel = widget.isBombReport
        ? 'Xác nhận báo bom đơn'
        : (widget.isMissedCallReturn
            ? 'Xác nhận & Quay về trả hàng'
            : (widget.isReturnComplete
                ? 'Xác nhận đã trả hàng'
                : (widget.isPickup
                    ? (widget.isFood
                        ? 'Xác nhận đã lấy món'
                        : 'Xác nhận đã lấy hàng')
                    : (widget.isFood
                        ? 'Xác nhận giao món thành công'
                        : 'Xác nhận giao thành công'))));

    return AlertDialog(
      backgroundColor: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(
            widget.isPickup
                ? Icons.inventory_2_rounded
                : Icons.verified_rounded,
            color: widget.isPickup ? AppColors.accent : AppColors.success,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: 240,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _bytes != null
                        ? AppColors.success.withValues(alpha: .5)
                        : AppColors.textMuted.withValues(alpha: .25),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _bytes != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(_bytes!, fit: BoxFit.cover),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: Material(
                              color: Colors.black54,
                              shape: const CircleBorder(),
                              child: IconButton(
                                tooltip: 'Xóa ảnh',
                                icon: const Icon(Icons.close,
                                    color: Colors.white, size: 18),
                                onPressed: () => setState(() => _bytes = null),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: _picking
                            ? const CircularProgressIndicator(
                                color: AppColors.accent)
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.camera_alt_outlined,
                                      size: 40,
                                      color: AppColors.textMuted
                                          .withValues(alpha: .8)),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Chưa có ảnh minh chứng',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textMuted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                      ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed:
                          _picking ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 18),
                      label: const Text('Chụp / Tải ảnh'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          _picking ? null : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Thư viện'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: GoogleFonts.inter(
                    color: AppColors.error,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _noteCtrl,
                maxLength: 200,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
                decoration: const InputDecoration(
                  labelText: 'Ghi chú (không bắt buộc)',
                  hintText: 'VD: Đã giao tận tay người nhận...',
                  counterText: '',
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _picking ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton.icon(
          onPressed: _bytes == null || _picking ? null : _confirm,
          icon: Icon(
            widget.isPickup
                ? Icons.check_circle_outline_rounded
                : Icons.verified_rounded,
            size: 18,
          ),
          label: Text(confirmLabel),
        ),
      ],
    );
  }
}

class ProofImagePreviewRow extends StatelessWidget {
  const ProofImagePreviewRow({
    super.key,
    this.pickupProofPath,
    this.deliveryProofPath,
    this.deliveryFailed = false,
  });

  final String? pickupProofPath;
  final String? deliveryProofPath;
  final bool deliveryFailed;

  void _openFullImage(BuildContext context, String label, String url) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: InteractiveViewer(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                    errorBuilder: (_, __, ___) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Không tải được ảnh minh chứng.'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, String label, String url, Color color) {
    return Expanded(
      child: InkWell(
        onTap: () => _openFullImage(context, label, url),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: .35)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 100,
                child: IgnorePointer(
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                    errorBuilder: (_, __, ___) => Center(
                      child: Icon(Icons.broken_image_outlined,
                          color: AppColors.textMuted),
                    ),
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.verified_rounded, color: color, size: 13),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pickupUrl = AuthService.resolveMediaUrl(pickupProofPath);
    final deliveryUrl = AuthService.resolveMediaUrl(deliveryProofPath);
    if (pickupUrl == null && deliveryUrl == null) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        if (pickupUrl != null)
          _tile(context, 'Minh chứng lấy hàng', pickupUrl, AppColors.accent),
        if (pickupUrl != null && deliveryUrl != null)
          const SizedBox(width: 10),
        if (deliveryUrl != null)
          _tile(
            context,
            deliveryFailed ? 'Minh chứng giao thất bại' : 'Minh chứng giao hàng',
            deliveryUrl,
            deliveryFailed ? AppColors.error : AppColors.success,
          ),
      ],
    );
  }
}
