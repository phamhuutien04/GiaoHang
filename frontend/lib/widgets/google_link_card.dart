import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

/// Thẻ "Liên kết Google" dùng chung cho mọi vai trò (khách, shipper, người bán, admin).
class GoogleLinkCard extends StatefulWidget {
  const GoogleLinkCard({super.key});

  @override
  State<GoogleLinkCard> createState() => _GoogleLinkCardState();
}

class _GoogleLinkCardState extends State<GoogleLinkCard> {
  final _auth = AuthService();
  Map<String, dynamic>? _status;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await _auth.googleLinkStatus();
      if (mounted) {
        setState(() {
          _status = status;
          _error = null;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _link() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (kIsWeb) {
        final url =
            await _auth.getGoogleLinkUrl(redirectOrigin: Uri.base.origin);
        await launchUrl(Uri.parse(url), webOnlyWindowName: '_self');
        return;
      }
      final rnd = Random.secure();
      const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
      final session =
          List.generate(24, (_) => chars[rnd.nextInt(chars.length)]).join();
      final url = await _auth.getGoogleLinkUrl(session: session);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      final deadline = DateTime.now().add(const Duration(minutes: 4));
      while (mounted && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        final res = await _auth.pollGoogleSession(session);
        if (res['status'] == 'done') {
          await _load();
          _toast('Đã liên kết tài khoản Google.');
          return;
        }
      }
      _toast('Hết thời gian chờ liên kết Google.');
    } on AuthException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Không thể liên kết Google. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlink() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy liên kết Google?'),
        content: const Text(
            'Bạn vẫn đăng nhập được bằng email và mật khẩu của tài khoản này.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Giữ lại')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hủy liên kết')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final res = await _auth.unlinkGoogle();
      await _load();
      if (mounted) _toast(res['message']?.toString() ?? 'Đã hủy liên kết.');
    } on AuthException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final linked = status?['linked'] == true;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(radius: 18),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.textMuted.withValues(alpha: .25)),
            ),
            child: const Icon(Icons.g_mobiledata_rounded,
                size: 32, color: Color(0xFFEA4335)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Liên kết Google',
                    style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  _error != null
                      ? _error!
                      : status == null
                          ? 'Đang tải…'
                          : linked
                              ? 'Đã liên kết: ${status['email'] ?? ''}'
                              : 'Liên kết để đăng nhập nhanh bằng Google.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                      color: linked ? AppColors.success : AppColors.textSecondary,
                      fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (status != null)
            linked
                ? OutlinedButton(
                    onPressed: _busy ? null : _unlink,
                    child: const Text('Hủy liên kết'),
                  )
                : FilledButton(
                    onPressed: _busy ? null : _link,
                    child: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Liên kết'),
                  ),
        ],
      ),
    );
  }
}
