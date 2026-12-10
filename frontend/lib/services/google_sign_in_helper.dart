import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'auth_service.dart';

String _generateSessionId() {
  final rnd = Random.secure();
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(24, (_) => chars[rnd.nextInt(chars.length)]).join();
}

/// Web: signs in within the SAME tab (redirect to Google, then back to the app).
/// Android/Desktop: external browser + session polling.
Future<Map<String, dynamic>?> signInWithGoogle(
  BuildContext context, {
  required AuthService auth,
}) async {
  if (kIsWeb) {
    final authUrl = await auth.getGoogleAuthUrl(
      mode: 'web',
      redirectOrigin: Uri.base.origin,
    );
    final opened = await launchUrl(
      Uri.parse(authUrl),
      webOnlyWindowName: '_self',
    );
    if (!opened) {
      throw const AuthException('Không mở được trang đăng nhập Google.');
    }
    return null;
  }

  final sessionId = _generateSessionId();
  final authUrl = await auth.getGoogleAuthUrl(
    mode: 'poll',
    session: sessionId,
  );
  final launched = await launchUrl(
    Uri.parse(authUrl),
    mode: LaunchMode.externalApplication,
  );
  if (!launched) {
    throw const AuthException('Không mở được trang đăng nhập Google.');
  }

  if (!context.mounted) return null;
  var cancelled = false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) => AlertDialog(
      title: const Text('Đang chờ đăng nhập Google'),
      content: const Row(
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Hoàn tất đăng nhập trên trình duyệt rồi quay lại ứng dụng.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            cancelled = true;
            Navigator.of(dialogCtx).pop();
          },
          child: const Text('Hủy'),
        ),
      ],
    ),
  );

  try {
    final deadline = DateTime.now().add(const Duration(minutes: 4));
    while (!cancelled && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (cancelled) break;
      final res = await auth.pollGoogleSession(sessionId);
      if (res['status'] == 'done' && res['token'] is String) {
        await auth.saveToken(res['token'] as String);
        final user = await auth.currentUser();
        if (context.mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        return user;
      }
    }
    if (!cancelled && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      throw const AuthException('Hết thời gian chờ đăng nhập Google.');
    }
    return null;
  } catch (e) {
    if (!cancelled && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    rethrow;
  }
}
