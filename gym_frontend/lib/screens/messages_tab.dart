// lib/screens/messages_tab.dart
// ✅ REDESIGN : version mobile-first épurée
// - Tabs Coach / Support fins et compacts (hauteur 44px)
// - Badges non-lus bien visibles
// - Pas de double Scaffold

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/message_provider.dart';
import '../services/message_service.dart';
import '../widgets/app_refresh_button.dart';
import 'messages_screen.dart';
import 'member_admin_chat_screen.dart';

const Color _kSurface = Color(0xFFFFFFFF);
const Color _kSurf2 = Color(0xFFEEF1F8);
const Color _kGreen = Color(0xFF00897B);
const Color _kPurple = Color(0xFF7B1FA2);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

class MessagesTab extends ConsumerStatefulWidget {
  final int memberId;

  const MessagesTab({super.key, required this.memberId});

  @override
  ConsumerState<MessagesTab> createState() => _MessagesTabState();
}

class _MessagesTabState extends ConsumerState<MessagesTab> {
  int _selectedIndex = 0;
  String? _supportDraft;

  void _selectSubTab(int index) {
    if (index == _selectedIndex) return;
    void apply() {
      if (mounted) setState(() => _selectedIndex = index);
    }
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadCoach =
        ref.watch(memberUnreadFromCoachProvider).valueOrNull ?? 0;
    final unreadAdmin =
        ref.watch(memberUnreadFromAdminProvider).valueOrNull ?? 0;

    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Messages',
                    style: TextStyle(
                      color: _kText,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                AppRefreshButton(
                  color: _kTextSub,
                  onPressed: () {
                    ref.invalidate(memberUnreadFromCoachProvider);
                    ref.invalidate(memberUnreadFromAdminProvider);
                  },
                ),
              ],
            ),
          ),
          // ── Tabs fins pleine largeur ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: _TabChip(
                    icon: Icons.sports_rounded,
                    label: 'Coach',
                    badge: unreadCoach,
                    color: _kGreen,
                    isSelected: _selectedIndex == 0,
                    onTap: () => _selectSubTab(0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TabChip(
                    icon: Icons.support_agent_rounded,
                    label: 'Support',
                    badge: unreadAdmin,
                    color: _kPurple,
                    isSelected: _selectedIndex == 1,
                    onTap: () => _selectSubTab(1),
                  ),
                ),
              ],
            ),
          ),
          if (_selectedIndex == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Réponse habituelle sous 24 h ouvrées.',
                    style: TextStyle(color: _kTextSub, fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('Question abonnement'),
                        onPressed: () {
                          _supportDraft =
                              'Bonjour, j\'ai une question concernant mon abonnement.';
                          _selectSubTab(1);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

          Expanded(
            child: _selectedIndex == 0
                ? _CoachChatPane(memberId: widget.memberId)
                : MemberAdminChatScreen(
                    key: ValueKey(_supportDraft ?? 'support'),
                    initialMessage: _supportDraft,
                    embedded: true,
                  ),
          ),
        ],
    );
  }
}

class _CoachChatPane extends ConsumerStatefulWidget {
  final int memberId;
  const _CoachChatPane({required this.memberId});

  @override
  ConsumerState<_CoachChatPane> createState() => _CoachChatPaneState();
}

class _CoachChatPaneState extends ConsumerState<_CoachChatPane> {
  String? _coachName;

  @override
  void initState() {
    super.initState();
    _loadCoach();
  }

  Future<void> _loadCoach() async {
    final name = await MessageService.getCoachUsername();
    if (mounted) setState(() => _coachName = name);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_coachName != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                const Icon(Icons.sports_rounded, color: _kGreen, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Votre coach : $_coachName',
                    style: const TextStyle(
                      color: _kText,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: MessagesScreen(
            memberId: widget.memberId,
            isCoach: false,
            embedded: true,
          ),
        ),
      ],
    );
  }
}

// ── Widget tab chip réutilisable ──
class _TabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badge;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabChip({
    required this.icon,
    required this.label,
    required this.badge,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: isSelected ? color.withValues(alpha: 0.12) : _kSurf2,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: isSelected ? color.withValues(alpha: 0.4) : _kBorder,
        width: isSelected ? 1.5 : 1,
      ),
    );

    return SizedBox(
      height: 44,
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            height: 44,
            decoration: decoration,
            child: _chipRow(),
          ),
        ),
      ),
    );
  }

  Widget _chipRow() {
    return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? color : _kTextSub, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? color : _kTextSub,
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (badge > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: _kRed,
                  borderRadius: BorderRadius.circular(16),
                ),
                constraints: const BoxConstraints(minWidth: 20),
                child: Text(
                  badge > 99 ? '99+' : '$badge',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        );
  }
}
