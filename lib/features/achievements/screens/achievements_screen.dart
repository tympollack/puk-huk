import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/puk_huk_theme.dart';
import '../../../data/models/player_model.dart';
import '../../../models/pukhuk_achievement.dart';
import '../../../services/player_repository.dart';
import '../../../theme/pukhuk_board_skins.dart';
import '../providers/achievements_provider.dart';

const Map<String, IconData> _iconMap = {
  'emoji_events': Icons.emoji_events,
  'whatshot': Icons.whatshot,
  'speed': Icons.speed,
  'gps_fixed': Icons.gps_fixed,
  'military_tech': Icons.military_tech,
  'workspace_premium': Icons.workspace_premium,
  'diamond': Icons.diamond,
  'social_distance': Icons.social_distance,
};

/// Achievements & Cosmetic Loadout Screen integrated with
/// `@digitalcanopy/achievements` milestone schema IDs.
class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  String? _selectedPuckSkin;
  String? _selectedTableSkin;
  bool _savingSkin = false;

  int _statValueFor(PlayerModel? player, String statKey) {
    if (player == null) return 0;
    switch (statKey) {
      case 'totalGames':
        return player.totalGames;
      case 'bestWinStreak':
        return player.bestWinStreak;
      case 'elo':
        return player.elo;
      case 'longestDistanceCm':
        return (player.longestPuckDistance * 100).round();
      case 'hangerCount':
        return player.achievements.contains('RAZOR_EDGE_HANGER') ||
                player.achievements.contains('sharpshooter')
            ? 1
            : 0;
      default:
        return 0;
    }
  }

  Future<void> _equipSkins(String puckSkin, String tableSkin) async {
    setState(() {
      _selectedPuckSkin = puckSkin;
      _selectedTableSkin = tableSkin;
      _savingSkin = true;
    });
    try {
      await ref.read(playerRepositoryProvider).setEquippedSkins(
            puckSkin: puckSkin,
            tableSkin: tableSkin,
          );
      ref.invalidate(currentPlayerProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save loadout: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingSkin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = ref.watch(unlockedAchievementIdsProvider);
    final player = ref.watch(currentPlayerProvider).value;
    final puckSkinId =
        _selectedPuckSkin ?? player?.equippedPuckSkin ?? 'classic';
    final tableSkinId =
        _selectedTableSkin ?? player?.equippedTableSkin ?? 'classic_maple';
    final crossAxisCount = MediaQuery.sizeOf(context).width >= 720 ? 3 : 2;

    return Scaffold(
      appBar: AppBar(title: const Text('ACHIEVEMENTS & LOADOUT')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _CosmeticLoadoutCard(
            selectedPuckSkin: puckSkinId,
            selectedTableSkin: tableSkinId,
            isSaving: _savingSkin,
            onSelectPuck: (id) => _equipSkins(id, tableSkinId),
            onSelectTable: (id) => _equipSkins(puckSkinId, id),
          ),
          const SizedBox(height: 20),
          Text(
            'CORE MILESTONES',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.88,
            ),
            itemCount: PukHukAchievement.coreMilestones.length,
            itemBuilder: (context, i) {
              final a = PukHukAchievement.coreMilestones[i];
              final currentVal = _statValueFor(player, a.statKey);
              final isUnlocked = unlocked.contains(a.id) ||
                  currentVal >= a.targetValue;
              return _MilestoneCard(
                achievement: a,
                currentValue: currentVal,
                isUnlocked: isUnlocked,
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CosmeticLoadoutCard extends StatelessWidget {
  final String selectedPuckSkin;
  final String selectedTableSkin;
  final bool isSaving;
  final ValueChanged<String> onSelectPuck;
  final ValueChanged<String> onSelectTable;

  const _CosmeticLoadoutCard({
    required this.selectedPuckSkin,
    required this.selectedTableSkin,
    required this.isSaving,
    required this.onSelectPuck,
    required this.onSelectTable,
  });

  @override
  Widget build(BuildContext context) {
    final tableSkin = PukHukBoardSkins.byId(selectedTableSkin);
    final puckSkin = PukHukBoardSkins.puckById(selectedPuckSkin);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'COSMETIC LOADOUT',
                  style: GoogleFonts.orbitron(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PukHukTheme.primary,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                if (isSaving)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(colors: tableSkin.plankColors),
                border: Border.all(color: tableSkin.hangerColor, width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [puckSkin.casingLight, puckSkin.casingDark],
                      ),
                      border: Border.all(color: puckSkin.primaryAccent, width: 3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${tableSkin.displayName} · ${puckSkin.displayName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: PukHukBoardSkins.all
                  .map(
                    (skin) => ChoiceChip(
                      label: Text(skin.displayName),
                      selected: tableSkin.id == skin.id,
                      onSelected: (_) => onSelectTable(skin.id),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: PukHukBoardSkins.puckSkins
                  .map(
                    (skin) => ChoiceChip(
                      label: Text(skin.displayName),
                      selected: puckSkin.id == skin.id,
                      onSelected: (_) => onSelectPuck(skin.id),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  final PukHukAchievement achievement;
  final int currentValue;
  final bool isUnlocked;

  const _MilestoneCard({
    required this.achievement,
    required this.currentValue,
    required this.isUnlocked,
  });

  @override
  Widget build(BuildContext context) {
    final progress = isUnlocked
        ? 1.0
        : achievement.progressFraction(currentValue);
    final color = isUnlocked ? PukHukTheme.eloGold : PukHukTheme.textSecondary;

    return Card(
      color: isUnlocked ? PukHukTheme.cardBg : PukHukTheme.surfaceVariant,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.14),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Icon(
                _iconMap[achievement.iconName] ?? Icons.star,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              achievement.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.orbitron(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isUnlocked
                    ? PukHukTheme.textPrimary
                    : PukHukTheme.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              achievement.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: PukHukTheme.hudBorder,
              color: isUnlocked ? PukHukTheme.eloGold : PukHukTheme.primary,
            ),
            const SizedBox(height: 6),
            Text(
              isUnlocked
                  ? 'UNLOCKED · ${achievement.rewardLabel}'
                  : 'Reward: ${achievement.rewardLabel}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: isUnlocked
                        ? PukHukTheme.eloGold
                        : PukHukTheme.textSecondary,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
