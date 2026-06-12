import 'package:flutter/material.dart';
import '../services/member_service.dart';

const Color _kSurface = Color(0xFFFFFFFF);
const Color _kSurf2 = Color(0xFFEEF1F8);
const Color _kGreen = Color(0xFF00897B);
const Color _kGreenL = Color(0xFFE0F2F1);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

/// Carte « Mes infos » — données compte membre (lecture seule pour le coach).
class CoachMemberInfoCard extends StatefulWidget {
  final int memberId;
  final String memberName;

  const CoachMemberInfoCard({
    super.key,
    required this.memberId,
    required this.memberName,
  });

  @override
  State<CoachMemberInfoCard> createState() => _CoachMemberInfoCardState();
}

class _CoachMemberInfoCardState extends State<CoachMemberInfoCard> {
  bool _loading = true;
  Map<String, dynamic>? _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await MemberService.getMemberProfile(
      widget.memberId,
      forceRefresh: true,
    );
    if (!mounted) return;
    setState(() {
      _profile = data;
      _loading = false;
    });
  }

  String _genderLabel(String? gender) {
    if (gender == null || gender.isEmpty) return '—';
    switch (gender.toUpperCase()) {
      case 'MALE':
        return 'Homme';
      case 'FEMALE':
        return 'Femme';
      default:
        return gender;
    }
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '—';
    final s = raw.toString();
    if (s.length >= 10) return s.substring(0, 10);
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final fullName = _profile?['fullName']?.toString() ?? widget.memberName;
    final initials = fullName
        .trim()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase())
        .take(2)
        .join();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _kGreenL,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.person_rounded, color: _kGreen, size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mes infos',
                        style: TextStyle(
                          color: _kText,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'Informations du compte membre',
                        style: TextStyle(color: _kTextSub, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _kBorder),
          Padding(
            padding: const EdgeInsets.all(14),
            child: _loading
                ? const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _kGreen),
                    ),
                  )
                : _profile == null
                    ? const Text(
                        'Impossible de charger les informations du membre.',
                        style: TextStyle(color: _kTextSub, fontSize: 12),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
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
                                    initials.isEmpty ? '?' : initials,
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
                                    Text(
                                      fullName,
                                      style: const TextStyle(
                                        color: _kText,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _genderLabel(_profile!['gender']?.toString()),
                                      style: const TextStyle(
                                        color: _kTextSub,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (_profile!['registrationDate'] != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Membre depuis ${_formatDate(_profile!['registrationDate'])}',
                                        style: const TextStyle(
                                          color: _kTextSub,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _infoTile(
                                  'Âge',
                                  _profile!['age'] != null
                                      ? '${_profile!['age']} ans'
                                      : '—',
                                  Icons.cake_rounded,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _infoTile(
                                  'Poids',
                                  _profile!['weight'] != null
                                      ? '${_profile!['weight']} kg'
                                      : '—',
                                  Icons.monitor_weight_rounded,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _infoTile(
                                  'Taille',
                                  _profile!['height'] != null
                                      ? '${_profile!['height']} cm'
                                      : '—',
                                  Icons.height_rounded,
                                ),
                              ),
                            ],
                          ),
                          if (_profile!['bmi'] != null) ...[
                            const SizedBox(height: 8),
                            _infoTile(
                              'IMC',
                              '${_profile!['bmi']} — ${_profile!['bmiCategory'] ?? ''}',
                              Icons.analytics_outlined,
                              fullWidth: true,
                            ),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(
    String label,
    String value,
    IconData icon, {
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _kSurf2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _kGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _kTextSub,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: _kText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
