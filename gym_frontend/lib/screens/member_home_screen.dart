import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/message_provider.dart';
import '../providers/member_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'member_notifications_screen.dart';
import 'dashboard_screen.dart';
import 'sessions_tab.dart';
import 'profile_tab.dart';
import 'messages_tab.dart';
import '../services/workout_plan_prefs.dart';
import '../utils/live_poll.dart';
import '../widgets/app_refresh_button.dart';
import '../providers/session_provider.dart';

// ─── Design tokens ───
const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kSurf2 = Color(0xFFEEF1F8);
const Color _kGreen = Color(0xFF00897B);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

class MemberHomeScreen extends ConsumerStatefulWidget {
  final int memberId;
  const MemberHomeScreen({super.key, required this.memberId});

  @override
  ConsumerState<MemberHomeScreen> createState() => _MemberHomeScreenState();
}

class _MemberHomeScreenState extends ConsumerState<MemberHomeScreen> {
  int _currentIndex = 0;
  final Map<int, Widget> _tabCache = {};

  @override
  void initState() {
    super.initState();
    WorkoutPlanPrefs.syncFromServer(widget.memberId);
    _tabCache[0] = DashboardScreen(memberId: widget.memberId);
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    void apply() {
      if (!mounted) return;
      _tabCache.putIfAbsent(index, () => _createTab(index));
      setState(() => _currentIndex = index);
    }
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  Widget _createTab(int index) {
    switch (index) {
      case 1:
        return SessionsTab(memberId: widget.memberId);
      case 2:
        return ProfileTab(memberId: widget.memberId);
      case 3:
        return MessagesTab(memberId: widget.memberId);
      case 0:
      default:
        return DashboardScreen(memberId: widget.memberId);
    }
  }

  void _refreshCurrentTab() {
    ref.invalidate(memberProvider(widget.memberId));
    ref.invalidate(activeSubscriptionProvider(widget.memberId));
    ref.invalidate(sessionsProvider(widget.memberId));
    ref.invalidate(memberUnreadFromCoachProvider);
    ref.invalidate(memberUnreadFromAdminProvider);
    WorkoutPlanPrefs.syncFromServer(widget.memberId);
  }

  @override
  Widget build(BuildContext context) {
    final page = _tabCache[_currentIndex] ?? _createTab(_currentIndex);

    return LiveProviderPoller(
      interval: const Duration(seconds: 30),
      onTick: () {
        ref.invalidate(memberUnreadFromCoachProvider);
        ref.invalidate(memberUnreadFromAdminProvider);
      },
      child: Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MemberHeader(
              memberId: widget.memberId,
              onRefresh: _refreshCurrentTab,
              onNotifications: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MemberNotificationsScreen(
                      memberId: widget.memberId,
                      onNavigateTab: _selectTab,
                    ),
                  ),
                );
              },
              onLogout: () async {
                await AuthService.logout();
                if (!mounted) return;
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              },
            ),
            Expanded(child: page),
          ],
        ),
      ),
      bottomNavigationBar: _MemberBottomNav(
        currentIndex: _currentIndex,
        onTap: _selectTab,
      ),
    ),
    );
  }
}

/// Barre du bas isolée : les mises à jour des providers ne rebuild pas tout l'écran.
class _MemberBottomNav extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _MemberBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCoach =
        ref.watch(memberUnreadFromCoachProvider).valueOrNull ?? 0;
    final unreadAdmin =
        ref.watch(memberUnreadFromAdminProvider).valueOrNull ?? 0;
    final totalUnread = unreadCoach + unreadAdmin;
    final messagesLabel =
        totalUnread > 0 ? 'Messages ($totalUnread)' : 'Messages';

    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      backgroundColor: _kSurface,
      selectedItemColor: _kGreen,
      unselectedItemColor: _kTextSub,
      selectedFontSize: 12,
      unselectedFontSize: 11,
      items: [
        const BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined, size: 24),
          activeIcon: Icon(Icons.home_rounded, size: 24),
          label: 'Accueil',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.fitness_center_outlined, size: 24),
          activeIcon: Icon(Icons.fitness_center_rounded, size: 24),
          label: 'Séances',
        ),
        const BottomNavigationBarItem(
          icon: Icon(Icons.person_outline_rounded, size: 24),
          activeIcon: Icon(Icons.person_rounded, size: 24),
          label: 'Espace',
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.forum_outlined, size: 24),
          activeIcon: const Icon(Icons.forum_rounded, size: 24),
          label: messagesLabel,
        ),
      ],
    );
  }
}

class _MemberHeader extends ConsumerWidget {
  final int memberId;
  final VoidCallback onRefresh;
  final VoidCallback onNotifications;
  final VoidCallback onLogout;

  const _MemberHeader({
    required this.memberId,
    required this.onRefresh,
    required this.onNotifications,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memberAsync = ref.watch(memberProvider(memberId));
    final subAsync = ref.watch(activeSubscriptionProvider(memberId));

    final fullName =
        memberAsync.valueOrNull?['fullName']?.toString() ?? 'Membre';
    final firstName = fullName.split(' ').first;
    final initials = fullName.trim().isEmpty
        ? 'M'
        : fullName
              .trim()
              .split(' ')
              .map((w) => w[0].toUpperCase())
              .take(2)
              .join();
    final subType = subAsync.valueOrNull?['subscription']?['type'];
    final daysRemaining = subAsync.valueOrNull?['daysRemaining'] ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _kSurface,
        border: const Border(bottom: BorderSide(color: _kBorder, width: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_kGreen, Color(0xFF00695C)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bonjour,',
                  style: TextStyle(color: _kTextSub, fontSize: 11),
                ),
                Text(
                  firstName,
                  style: const TextStyle(
                    color: _kText,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subType != null && daysRemaining > 0)
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: daysRemaining < 7 ? _kRed : _kGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '$subType • $daysRemaining jours restants',
                          style: TextStyle(
                            color: daysRemaining < 7 ? _kRed : _kTextSub,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          AppRefreshButton(onPressed: onRefresh),
          const SizedBox(width: 4),
          IconButton(
            onPressed: onNotifications,
            icon: const Icon(Icons.notifications_none_rounded, size: 22),
            tooltip: 'Notifications',
            style: IconButton.styleFrom(
              backgroundColor: _kSurf2,
              side: const BorderSide(color: _kBorder),
              minimumSize: const Size(40, 40),
              fixedSize: const Size(40, 40),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 22),
            tooltip: 'Se déconnecter',
            style: IconButton.styleFrom(
              backgroundColor: _kSurf2,
              side: const BorderSide(color: _kBorder),
              minimumSize: const Size(40, 40),
              fixedSize: const Size(40, 40),
            ),
          ),
        ],
      ),
    );
  }
}
