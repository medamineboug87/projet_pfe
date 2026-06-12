import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/live_poll.dart';
import '../services/auth_service.dart';
import '../services/message_service.dart';
import '../services/admin_service.dart';

const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kSurf2 = Color(0xFFEEF1F8);
const Color _kGreen = Color(0xFF00C853);
const Color _kGreenL = Color(0xFFE8F5E9);
const Color _kBlue = Color(0xFF1976D2);
const Color _kBlueL = Color(0xFFE3F2FD);
const Color _kOrange = Color(0xFFF57C00);
const Color _kRed = Color(0xFFE53935);
const Color _kRedL = Color(0xFFFFEBEE);
const Color _kPurple = Color(0xFF7B1FA2);
const Color _kPurpleL = Color(0xFFF3E5F5);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);
const Color _kMeBubble = Color(0xFF00C853);

// ════════════════════════════════════════════════════════════════
// ÉCRAN MESSAGERIE ADMIN
// ════════════════════════════════════════════════════════════════

class AdminMessagesScreen extends StatefulWidget {
  const AdminMessagesScreen({super.key});

  @override
  State<AdminMessagesScreen> createState() => _AdminMessagesScreenState();
}

class _AdminMessagesScreenState extends State<AdminMessagesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _members = [];
  List<dynamic> _coaches = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadUsers();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final members = await AdminService.getAllMembers();
    final coaches = await AdminService.getAllCoaches();
    if (mounted) {
      setState(() {
        _members = members;
        _coaches = coaches;
        _isLoading = false;
      });
    }
  }

  void _showBroadcastDialog() {
    final controller = TextEditingController();
    String target = 'ALL';
    bool isSending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: _kSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.campaign_rounded, color: _kPurple, size: 22),
              SizedBox(width: 10),
              Text(
                'Message broadcast',
                style: TextStyle(color: _kText, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Envoyer à :',
                  style: TextStyle(
                    color: _kTextSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _BroadcastChip(
                      label: 'Tous',
                      value: 'ALL',
                      selected: target,
                      onTap: (v) => setD(() => target = v),
                    ),
                    const SizedBox(width: 8),
                    _BroadcastChip(
                      label: 'Membres',
                      value: 'MEMBERS',
                      selected: target,
                      onTap: (v) => setD(() => target = v),
                    ),
                    const SizedBox(width: 8),
                    _BroadcastChip(
                      label: 'Coachs',
                      value: 'COACHES',
                      selected: target,
                      onTap: (v) => setD(() => target = v),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Votre message…',
                    filled: true,
                    fillColor: _kSurf2,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: isSending
                  ? null
                  : () async {
                      if (controller.text.trim().isEmpty) return;
                      setD(() => isSending = true);
                      final result = await MessageService.adminBroadcast(
                        target: target,
                        content: controller.text.trim(),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            result != null
                                ? 'Message envoyé !'
                                : 'Erreur envoi',
                          ),
                          backgroundColor:
                              result != null ? _kGreen : _kRed,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
              icon: isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 16),
              label: const Text('Envoyer'),
              style: FilledButton.styleFrom(backgroundColor: _kPurple),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBroadcastHistory() async {
    final history = await MessageService.getBroadcastHistory();
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        title: const Row(
          children: [
            Icon(Icons.history_rounded, color: _kPurple, size: 20),
            SizedBox(width: 8),
            Text(
              'Historique broadcasts',
              style: TextStyle(
                color: _kText,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 360,
          height: 380,
          child: history.isEmpty
              ? const Center(
                  child: Text(
                    'Aucun message envoyé',
                    style: TextStyle(color: _kTextSub),
                  ),
                )
              : ListView.separated(
                  itemCount: history.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: _kBorder),
                  itemBuilder: (_, i) {
                    final h = history[i] as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _kPurpleL,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  h['target']?.toString() ?? 'ALL',
                                  style: const TextStyle(
                                    color: _kPurple,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  h['sentAt']?.toString() ?? '',
                                  style: const TextStyle(
                                    color: _kTextSub,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            h['content']?.toString() ?? '',
                            style: const TextStyle(
                              color: _kText,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Barre avec tabs + boutons broadcast ──
        Container(
          color: _kSurface,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Messagerie',
                        style: TextStyle(
                          color: _kText,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.history_rounded,
                        color: _kTextSub,
                        size: 20,
                      ),
                      tooltip: 'Historique broadcast',
                      onPressed: _showBroadcastHistory,
                    ),
                    FilledButton.icon(
                      onPressed: _showBroadcastDialog,
                      icon: const Icon(Icons.campaign_rounded, size: 16),
                      label: const Text('Broadcast'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _kPurple,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        textStyle: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabController,
                labelColor: _kGreen,
                unselectedLabelColor: _kTextSub,
                indicatorColor: _kGreen,
                tabs: const [
                  Tab(text: 'Membres'),
                  Tab(text: 'Coachs'),
                ],
              ),
              const Divider(height: 0.5, color: _kBorder),
            ],
          ),
        ),

        // ── Contenu ──
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: _kGreen),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildUserList(_members, isCoach: false),
                    _buildUserList(_coaches, isCoach: true),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildUserList(List<dynamic> users, {required bool isCoach}) {
    if (users.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isCoach ? Icons.sports_rounded : Icons.people_rounded,
              color: _kTextSub,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              isCoach ? 'Aucun coach' : 'Aucun membre',
              style: const TextStyle(color: _kTextSub),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadUsers,
      color: _kGreen,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: users.length,
        itemBuilder: (_, i) =>
            _buildUserTile(users[i], isCoach: isCoach),
      ),
    );
  }

  Widget _buildUserTile(Map<String, dynamic> user, {required bool isCoach}) {
    final color = isCoach ? _kBlue : _kGreen;
    final icon = isCoach ? Icons.sports_rounded : Icons.person_rounded;
    final int userId = (user['userId'] as num?)?.toInt() ?? 0;
    final String? username = user['username'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          user['fullName']?.toString() ?? 'N/A',
          style: const TextStyle(
            color: _kText,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          user['email']?.toString() ?? '',
          style: const TextStyle(color: _kTextSub, fontSize: 12),
        ),
        trailing: userId == 0
            ? const Icon(Icons.error_outline, color: _kRed)
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: color.withValues(alpha: 0.25)),
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: color,
                    size: 18,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AdminDirectMessageScreen(
                        userId: userId,
                        userName: user['fullName']?.toString() ?? 'N/A',
                        isCoach: isCoach,
                        coachUsername: username,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _BroadcastChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final void Function(String) onTap;

  const _BroadcastChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = selected == value;
    return GestureDetector(
      onTap: () => onTap(value),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _kPurple : _kSurf2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? _kPurple
                : _kBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _kTextSub,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// ÉCRAN CONVERSATION DIRECTE admin ↔ utilisateur
// ════════════════════════════════════════════════════════════

class AdminDirectMessageScreen extends StatefulWidget {
  final int userId;
  final String userName;
  final bool isCoach;
  final String? coachUsername;

  const AdminDirectMessageScreen({
    super.key,
    required this.userId,
    required this.userName,
    required this.isCoach,
    this.coachUsername,
  });

  @override
  State<AdminDirectMessageScreen> createState() =>
      _AdminDirectMessageScreenState();
}

class _AdminDirectMessageScreenState
    extends State<AdminDirectMessageScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  List<dynamic> _messages = [];
  bool _isLoading = true;
  String? _adminUsername;
  String? _receiverUsername;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    _adminUsername = await AuthService.getUsername();
    if (widget.coachUsername != null) {
      _receiverUsername = widget.coachUsername;
    } else if (!widget.isCoach) {
      _receiverUsername =
          await MessageService.getMemberUsername(widget.userId);
    }
    await _loadMessages();
    _pollingTimer =
        Timer.periodic(kLiveMessagePollInterval, (_) {
      if (mounted) _loadMessages(quiet: true);
    });
  }

  Future<void> _loadMessages({bool quiet = false}) async {
    final msgs =
        await MessageService.getAdminConversationWithUser(widget.userId);
    if (mounted) {
      setState(() {
        _messages = msgs;
        if (!quiet) _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _receiverUsername == null) return;
    _controller.clear();
    await MessageService.sendAdminMessageToUser(
      receiverUsername: _receiverUsername!,
      content: text,
    );
    await _loadMessages(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isCoach ? _kBlue : _kGreen;
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: _kText),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Icon(
                widget.isCoach
                    ? Icons.sports_rounded
                    : Icons.person_rounded,
                color: color,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.userName,
                style: const TextStyle(
                  color: _kText,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: _kTextSub,
              size: 20,
            ),
            onPressed: () => _loadMessages(),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(0.5),
          child: Divider(height: 0.5, color: _kBorder),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: _kGreen),
                    )
                  : _messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: _kTextSub,
                                size: 40,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Aucun message',
                                style: TextStyle(color: _kTextSub),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            16,
                            16,
                            8,
                          ),
                          itemCount: _messages.length,
                          itemBuilder: (_, i) {
                            final msg =
                                _messages[i] as Map<String, dynamic>;
                            final isMe =
                                msg['sender']?['username'] ==
                                _adminUsername;
                            final isUnread =
                                msg['isRead'] == false;
                            return _buildBubble(
                              msg,
                              isMe,
                              isUnread,
                              color,
                            );
                          },
                        ),
            ),
            _buildInputBar(color),
          ],
        ),
      ),
    );
  }

  Widget _buildBubble(
    Map<String, dynamic> msg,
    bool isMe,
    bool isUnread,
    Color accentColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.isCoach
                    ? Icons.sports_rounded
                    : Icons.person_rounded,
                color: accentColor,
                size: 14,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isMe ? _kMeBubble : _kSurface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft:
                      Radius.circular(isMe ? 16 : 4),
                  bottomRight:
                      Radius.circular(isMe ? 4 : 16),
                ),
                border: isMe
                    ? null
                    : Border.all(
                        color: isUnread
                            ? accentColor.withValues(alpha: 0.4)
                            : _kBorder,
                      ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: isMe
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Text(
                    msg['content']?.toString() ?? '',
                    style: TextStyle(
                      color: isMe ? Colors.white : _kText,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(msg['sentAt']?.toString()),
                        style: TextStyle(
                          color: isMe
                              ? Colors.white70
                              : _kTextSub,
                          fontSize: 10,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 4),
                        Icon(
                          isUnread
                              ? Icons.done_rounded
                              : Icons.done_all_rounded,
                          size: 13,
                          color: isUnread
                              ? Colors.white70
                              : Colors.white,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (isMe) const SizedBox(width: 34),
        ],
      ),
    );
  }

  Widget _buildInputBar(Color accentColor) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).viewInsets.bottom + 10,
      ),
      decoration: const BoxDecoration(
        color: _kSurface,
        border: Border(top: BorderSide(color: _kBorder, width: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: 'Écrire un message…',
                hintStyle: const TextStyle(
                  color: _kTextSub,
                  fontSize: 14,
                ),
                filled: true,
                fillColor: _kSurf2,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(String? raw) {
    if (raw == null) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
