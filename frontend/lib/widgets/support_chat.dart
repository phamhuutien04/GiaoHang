import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class SupportChatButton extends StatefulWidget {
  const SupportChatButton({super.key});

  @override
  State<SupportChatButton> createState() => _SupportChatButtonState();
}

class _SupportChatButtonState extends State<SupportChatButton> {
  final _auth = AuthService();
  int _unreadCount = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchUnread();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _fetchUnread(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchUnread() async {
    try {
      final res = await _auth.getMySupportMessages();
      if (!mounted) return;
      final count = (res['unreadCount'] as num?)?.toInt() ?? 0;
      if (count != _unreadCount) {
        setState(() => _unreadCount = count);
      }
    } catch (_) {}
  }

  Future<void> _openChat() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const SupportChatScreen()),
    );
    if (mounted) _fetchUnread();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Nhắn tin CSKH',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _openChat,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration:
                  AppDeco.iconBox(AppColors.surfaceElevated, radius: 10),
              child: Icon(
                Icons.support_agent_rounded,
                color: _unreadCount > 0
                    ? AppColors.success
                    : AppColors.textSecondary,
                size: 19,
              ),
            ),
            if (_unreadCount > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.surfaceCard,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    _unreadCount > 9 ? '9+' : '$_unreadCount',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key});

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final _auth = AuthService();
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _loading = true;
  bool _sending = false;
  String? _error;
  List<Map<String, dynamic>> _messages = const [];
  Timer? _pollTimer;

  static const _quickTopics = <String>[
    'Hỗ trợ đơn hàng hiện tại',
    'Vấn đề nạp / rút tiền ví',
    'Khiếu nại / báo sự cố giao hàng',
    'Hỗ trợ tài khoản',
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _auth.getMySupportMessages(markRead: true);
      if (!mounted) return;
      final raw = (res['messages'] as List<dynamic>?) ?? const [];
      final next = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final grew = next.length > _messages.length;
      setState(() {
        _messages = next;
        _loading = false;
        _error = null;
      });
      if (!silent || grew) _scrollToBottom();
    } on AuthException catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || silent) return;
      setState(() {
        _error = 'Không tải được hội thoại CSKH.';
        _loading = false;
      });
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _msgCtrl.text).trim();
    if (text.isEmpty || _sending) return;
    if (preset == null) _msgCtrl.clear();
    setState(() => _sending = true);
    try {
      await _auth.sendMySupportMessage(text);
      await _load(silent: true);
      _scrollToBottom();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _fmtTime(dynamic raw) {
    final dt = DateTime.tryParse((raw ?? '').toString())?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)} · ${two(dt.day)}/${two(dt.month)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  // ── Header ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.card(radius: 12),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: AppColors.textSecondary,
                              size: 17,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: AppDeco.iconBox(
                            AppColors.success.withValues(alpha: .16),
                            radius: 12,
                          ),
                          child: const Icon(Icons.support_agent_rounded,
                              color: AppColors.success, size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Chăm sóc khách hàng (CSKH)',
                                style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Nhắn trực tiếp cho quản trị viên · Phản hồi nhanh',
                                style: GoogleFonts.inter(
                                  color: AppColors.success,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: AppColors.textMuted.withValues(alpha: .16),
                  ),

                  // ── Messages ──
                  Expanded(
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          )
                        : _error != null
                            ? Center(
                                child: Text(
                                  _error!,
                                  style:
                                      GoogleFonts.inter(color: AppColors.error),
                                ),
                              )
                            : _messages.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.support_agent_rounded,
                                            size: 48,
                                            color: AppColors.accent,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            'Xin chào! Bạn cần CSKH hỗ trợ điều gì?',
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.inter(
                                              color: AppColors.textPrimary,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            alignment: WrapAlignment.center,
                                            children: [
                                              for (final q in _quickTopics)
                                                ActionChip(
                                                  label: Text(
                                                    q,
                                                    style: GoogleFonts.inter(
                                                        fontSize: 12),
                                                  ),
                                                  onPressed: () => _send(q),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollCtrl,
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 14, 16, 14),
                                    itemCount: _messages.length,
                                    itemBuilder: (_, i) {
                                      final m = _messages[i];
                                      final isAdmin =
                                          m['senderRole'] == 'admin';
                                      return Align(
                                        alignment: isAdmin
                                            ? Alignment.centerLeft
                                            : Alignment.centerRight,
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 10),
                                          constraints: const BoxConstraints(
                                              maxWidth: 460),
                                          decoration: BoxDecoration(
                                            color: isAdmin
                                                ? AppColors.surfaceCard
                                                : AppColors.accent,
                                            borderRadius: BorderRadius.only(
                                              topLeft:
                                                  const Radius.circular(16),
                                              topRight:
                                                  const Radius.circular(16),
                                              bottomLeft: Radius.circular(
                                                  isAdmin ? 4 : 16),
                                              bottomRight: Radius.circular(
                                                  isAdmin ? 16 : 4),
                                            ),
                                            border: isAdmin
                                                ? Border.all(
                                                    color: AppColors.textMuted
                                                        .withValues(alpha: .2))
                                                : null,
                                          ),
                                          child: Column(
                                            crossAxisAlignment: isAdmin
                                                ? CrossAxisAlignment.start
                                                : CrossAxisAlignment.end,
                                            children: [
                                              if (isAdmin)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 3),
                                                  child: Text(
                                                    'CSKH ShipMatch',
                                                    style: GoogleFonts.inter(
                                                      color: AppColors.success,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              Text(
                                                (m['message'] ?? '').toString(),
                                                style: GoogleFonts.inter(
                                                  color: isAdmin
                                                      ? AppColors.textPrimary
                                                      : Colors.white,
                                                  fontSize: 13.5,
                                                  height: 1.4,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                _fmtTime(m['createdAt']),
                                                style: GoogleFonts.inter(
                                                  color: isAdmin
                                                      ? AppColors.textMuted
                                                      : Colors.white70,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                  ),

                  // ── Input Bar ──
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceCard,
                      border: Border(
                        top: BorderSide(
                          color: AppColors.textMuted.withValues(alpha: .16),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msgCtrl,
                            maxLines: 3,
                            minLines: 1,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Nhập tin nhắn gửi CSKH...',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _sending ? null : () => _send(),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 19),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminSupportInboxView extends StatefulWidget {
  const AdminSupportInboxView({super.key});

  @override
  State<AdminSupportInboxView> createState() => _AdminSupportInboxViewState();
}

class _AdminSupportInboxViewState extends State<AdminSupportInboxView> {
  final _auth = AuthService();
  final _replyCtrl = TextEditingController();
  bool _loadingThreads = true;
  bool _loadingMessages = false;
  bool _sending = false;
  List<Map<String, dynamic>> _threads = const [];
  int? _selectedUserId;
  Map<String, dynamic>? _selectedUser;
  List<Map<String, dynamic>> _messages = const [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadThreads();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadThreads(silent: true);
      if (_selectedUserId != null) {
        _loadThreadMessages(_selectedUserId!, silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _replyCtrl.dispose();
    super.dispose();
  }

  String _roleLabel(String role) => switch (role) {
        'driver' => 'Shipper',
        'business' => 'Người bán',
        'customer' => 'Khách hàng',
        _ => role,
      };

  Future<void> _loadThreads({bool silent = false}) async {
    if (!silent) setState(() => _loadingThreads = true);
    try {
      final list = await _auth.adminSupportThreads();
      if (!mounted) return;
      setState(() {
        _threads = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loadingThreads = false;
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _loadingThreads = false);
    }
  }

  Future<void> _loadThreadMessages(int userId, {bool silent = false}) async {
    if (!silent) {
      setState(() {
        _selectedUserId = userId;
        _loadingMessages = true;
      });
    }
    try {
      final res = await _auth.adminSupportMessages(userId);
      if (!mounted || _selectedUserId != userId) return;
      final raw = (res['messages'] as List<dynamic>?) ?? const [];
      setState(() {
        _selectedUser = res['user'] as Map<String, dynamic>?;
        _messages = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loadingMessages = false;
      });
      if (!silent) _loadThreads(silent: true);
    } catch (_) {
      if (mounted && !silent) setState(() => _loadingMessages = false);
    }
  }

  Future<void> _sendReply() async {
    final uid = _selectedUserId;
    final text = _replyCtrl.text.trim();
    if (uid == null || text.isEmpty || _sending) return;
    _replyCtrl.clear();
    setState(() => _sending = true);
    try {
      await _auth.adminReplySupport(uid, text);
      await _loadThreadMessages(uid, silent: true);
      await _loadThreads(silent: true);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingThreads) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_threads.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Chưa có tin nhắn CSKH nào từ Khách hàng, Người bán hoặc Shipper.'),
        ),
      );
    }

    return SizedBox(
      height: 560,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 280,
            child: Card(
              child: ListView.separated(
                padding: const EdgeInsets.all(8),
                itemCount: _threads.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final t = _threads[i];
                  final uid = (t['userId'] as num).toInt();
                  final unread = (t['unreadCount'] as num?)?.toInt() ?? 0;
                  final selected = _selectedUserId == uid;
                  return ListTile(
                    selected: selected,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            (t['fullName'] ?? t['email'] ?? '#$uid').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                        ),
                        if (unread > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$unread',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '${_roleLabel((t['role'] ?? '').toString())} · ${(t['lastMessage'] ?? '').toString()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () => _loadThreadMessages(uid),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Card(
              child: _selectedUserId == null
                  ? const Center(
                      child: Text('Chọn một hội thoại bên trái để phản hồi.'),
                    )
                  : Column(
                      children: [
                        ListTile(
                          title: Text(
                            (_selectedUser?['fullName'] ??
                                    _selectedUser?['email'] ??
                                    'Người dùng')
                                .toString(),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${_roleLabel((_selectedUser?['role'] ?? '').toString())} · ${_selectedUser?['email'] ?? ''}${_selectedUser?['phone'] != null ? ' · ${_selectedUser!['phone']}' : ''}',
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: _loadingMessages
                              ? const Center(child: CircularProgressIndicator())
                              : ListView.builder(
                                  padding: const EdgeInsets.all(14),
                                  itemCount: _messages.length,
                                  itemBuilder: (_, i) {
                                    final m = _messages[i];
                                    final isAdmin = m['senderRole'] == 'admin';
                                    return Align(
                                      alignment: isAdmin
                                          ? Alignment.centerRight
                                          : Alignment.centerLeft,
                                      child: Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 9),
                                        constraints: const BoxConstraints(
                                            maxWidth: 420),
                                        decoration: BoxDecoration(
                                          color: isAdmin
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .secondaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          (m['message'] ?? '').toString(),
                                          style: TextStyle(
                                            color: isAdmin
                                                ? Colors.white
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .onSurface,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _replyCtrl,
                                  onSubmitted: (_) => _sendReply(),
                                  decoration: const InputDecoration(
                                    hintText: 'Nhập nội dung phản hồi...',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.icon(
                                onPressed: _sending ? null : _sendReply,
                                icon: const Icon(Icons.send_rounded, size: 17),
                                label: const Text('Gửi'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
