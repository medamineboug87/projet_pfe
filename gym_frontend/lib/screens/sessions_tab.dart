// lib/screens/sessions_tab.dart
// ✅ CORRIGÉ : version mobile-first
// - Suppression du double Scaffold
// - TabBar sorti de l'AppBar, intégré dans le body
// - IndexedStack au lieu de TabBarView (pas de conflit de navigation)

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/member_session_launcher.dart';
import '../providers/session_provider.dart';
import '../widgets/app_refresh_button.dart';
import 'sessions_history_screen.dart';

const Color _kSurface = Color(0xFFFFFFFF);
const Color _kGreen = Color(0xFF00897B);
const Color _kBlue = Color(0xFF1976D2);
const Color _kOrange = Color(0xFFF57C00);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

class SessionsTab extends ConsumerStatefulWidget {
  final int memberId;

  const SessionsTab({super.key, required this.memberId});

  @override
  ConsumerState<SessionsTab> createState() => _SessionsTabState();
}

class _SessionsTabState extends ConsumerState<SessionsTab> {
  int _selectedIndex = 0; // 0 = Nouvelle, 1 = Historique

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
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Séances',
                    style: TextStyle(
                      color: _kText,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                AppRefreshButton(
                  color: _kTextSub,
                  onPressed: () =>
                      ref.invalidate(sessionsProvider(widget.memberId)),
                ),
              ],
            ),
          ),
          // ✅ TabBar intégré dans le body (header collé)
          Container(
            color: Colors.transparent,
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTabChip(
                          icon: Icons.add_circle_outline,
                          label: 'Nouvelle',
                          isSelected: _selectedIndex == 0,
                          onTap: () => _selectSubTab(0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildTabChip(
                          icon: Icons.history,
                          label: 'Historique',
                          isSelected: _selectedIndex == 1,
                          onTap: () => _selectSubTab(1),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 0.5, color: _kBorder),
              ],
            ),
          ),
          // ✅ Contenu avec IndexedStack (pas de conflit)
          Expanded(
            child: _selectedIndex == 0
                ? _buildNewSessionTab()
                : SessionsHistoryScreen(
                    memberId: widget.memberId,
                    embedded: true,
                  ),
          ),
        ],
    );
  }

  Widget _buildTabChip({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final color = isSelected ? _kGreen : _kTextSub;
    final backgroundColor = isSelected
        ? _kGreen.withValues(alpha: 0.12)
        : Colors.transparent;

    final decoration = BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: isSelected ? _kGreen.withValues(alpha: 0.4) : _kBorder,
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNewSessionTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: _kGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Icon(Icons.fitness_center, size: 50, color: _kGreen),
            ),
            const SizedBox(height: 24),
            const Text(
              'Prêt pour une séance ?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: _kText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enregistrez votre entraînement et obtenez\nune analyse IA personnalisée',
              textAlign: TextAlign.center,
              style: TextStyle(color: _kTextSub, fontSize: 14),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => MemberSessionLauncher.showStartChooser(
                  context,
                  memberId: widget.memberId,
                  onSessionFinished: (saved) {
                    if (saved == true && mounted) {
                      setState(() => _selectedIndex = 1);
                    }
                  },
                ),
                icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                label: const Text(
                  'Démarrer une séance',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kGreen,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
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
