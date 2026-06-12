import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_colors.dart';
import '../widgets/member_ai_insight_section.dart';
import '../providers/prediction_provider.dart';
import '../providers/session_provider.dart';
import '../widgets/app_refresh_button.dart';

/// Écran "Mon analyse IA" — affiche l'analyse complète (fatigue, blessure,
/// surcharge) extraite de la dernière séance du membre.
///
/// Utilise [MemberAiInsightSection] pour préserver la logique existante.
class MemberAiScreen extends ConsumerWidget {
  final int memberId;

  const MemberAiScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Mon analyse IA',
          style: TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.text),
        shape: const Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
        actions: [
          AppRefreshButton(
            color: AppColors.textSub,
            onPressed: () {
              ref.invalidate(lastPredictionProvider(memberId));
              ref.invalidate(sessionsProvider(memberId));
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(lastPredictionProvider(memberId));
          ref.invalidate(sessionsProvider(memberId));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            MemberAiInsightSection(memberId: memberId),
          ],
        ),
      ),
    );
  }
}
