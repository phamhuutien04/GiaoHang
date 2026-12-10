import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/web_url_helper_stub.dart'
    if (dart.library.html) '../../services/web_url_helper_web.dart';
import '../dashboard/dashboard_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _initialLoginError;
  String? _linkNotice;
  late final Future<Map<String, dynamic>?> _session = _restoreSession();

  Future<Map<String, dynamic>?> _restoreSession() async {
    final auth = AuthService();
    final params = Uri.base.queryParameters;
    final googleError = params['googleError'];
    final googleToken = params['googleToken'] ?? params['token'];

    if (params['googleLinked'] == '1') {
      _linkNotice = 'Đã liên kết tài khoản Google.';
      clearBrowserQueryParams();
    } else if ((params['googleLinkError'] ?? '').isNotEmpty) {
      _linkNotice = params['googleLinkError'];
      clearBrowserQueryParams();
    }

    if (googleError != null && googleError.isNotEmpty) {
      _initialLoginError = googleError;
      clearBrowserQueryParams();
    } else if (googleToken != null && googleToken.isNotEmpty) {
      await auth.saveToken(googleToken);
      clearBrowserQueryParams();
    }

    if (await auth.readToken() == null) return null;
    try {
      return await auth.currentUser();
    } on AuthException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: _session,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final user = snapshot.data;
          final notice = _linkNotice;
          if (user != null && notice != null) {
            _linkNotice = null;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(notice)));
              }
            });
          }
          return user == null
              ? LoginScreen(initialError: _initialLoginError)
              : DashboardScreen(user: user);
        },
      );
}
