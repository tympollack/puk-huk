import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/puk_huk_theme.dart';
import '../../../data/models/player_model.dart';
import '../../../services/leaderboard_service.dart';

enum _LeaderboardMode { elo, topSpeed }

/// Global Leaderboard Screen displaying Top 50 players sorted by ELO or
/// Top Speed records, with the current user's row pinned at the bottom.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  _LeaderboardMode _mode = _LeaderboardMode.elo;

  @override
  Widget build(BuildContext context) {
    final currentPlayer = ref.watch(currentPlayerProvider).value;
    final entriesAsync = _mode == _LeaderboardMode.elo
        ? ref.watch(globalLeaderboardProvider)
        : ref.watch(globalSpeedLeaderboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('LEADERBOARD'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<_LeaderboardMode>(
              segments: const [
                ButtonSegment(
                  value: _LeaderboardMode.elo,
                  icon: Icon(Icons.emoji_events_outlined, size: 16),
                  label: Text('TOP 50 ELO'),
                ),
                ButtonSegment(
                  value: _LeaderboardMode.topSpeed,
                  icon: Icon(Icons.speed, size: 16),
                  label: Text('TOP SPEED'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selected) {
                if (selected.isNotEmpty) {
                  final nextMode = selected.first;
                  if (nextMode == _LeaderboardMode.topSpeed) {
                    ref.invalidate(globalSpeedLeaderboardProvider);
                  } else {
                    ref.invalidate(globalLeaderboardProvider);
                  }
                  setState(() => _mode = nextMode);
                }
              },
            ),
          ),
          Expanded(
            child: entriesAsync.when(
              data: (entries) {
                final top50 = entries.take(50).toList();
                if (top50.isEmpty) {
                  return Center(
                    child: Text(
                      _mode == _LeaderboardMode.elo
                          ? 'No ranked players yet.'
                          : 'No puck speed records yet.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: PukHukTheme.textSecondary,
                          ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: top50.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = top50[index];
                    final isMe = entry.uid == currentPlayer?.uid;
                    return _LeaderboardRow(
                      entry: entry,
                      mode: _mode,
                      isCurrentUser: isMe,
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Unable to load leaderboard: $e'),
                ),
              ),
            ),
          ),
          if (currentPlayer != null)
            _PinnedUserRow(
              player: currentPlayer,
              mode: _mode,
              rank: _resolveCurrentRank(entriesAsync.value, currentPlayer.uid),
            ),
        ],
      ),
    );
  }

  int? _resolveCurrentRank(List<LeaderboardEntry>? entries, String uid) {
    if (entries == null) return null;
    final match = entries.where((e) => e.uid == uid).firstOrNull;
    return match?.rank;
  }
}

class _LeaderboardRow extends StatelessWidget {
  final LeaderboardEntry entry;
  final _LeaderboardMode mode;
  final bool isCurrentUser;

  const _LeaderboardRow({
    required this.entry,
    required this.mode,
    required this.isCurrentUser,
  });

  @override
  Widget build(BuildContext context) {
    final metricText = mode == _LeaderboardMode.elo
        ? '${entry.elo} ELO'
        : '${entry.highestPuckSpeed.toStringAsFixed(2)} m/s';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCurrentUser ? PukHukTheme.primary : PukHukTheme.hudBorder,
          width: isCurrentUser ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        leading: SizedBox(
          width: 40,
          child: Text(
            '#${entry.rank}',
            style: GoogleFonts.orbitron(
              fontWeight: FontWeight.w700,
              color: entry.rank <= 3
                  ? PukHukTheme.eloGold
                  : PukHukTheme.textSecondary,
            ),
          ),
        ),
        title: Text(
          entry.displayName,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${entry.tier.toUpperCase()} · ${entry.wins}W',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: Text(
          metricText,
          style: GoogleFonts.orbitron(
            fontWeight: FontWeight.w700,
            color: mode == _LeaderboardMode.elo
                ? PukHukTheme.primary
                : PukHukTheme.secondary,
          ),
        ),
      ),
    );
  }
}

class _PinnedUserRow extends StatelessWidget {
  final PlayerModel player;
  final _LeaderboardMode mode;
  final int? rank;

  const _PinnedUserRow({
    required this.player,
    required this.mode,
    required this.rank,
  });

  @override
  Widget build(BuildContext context) {
    final metricText = mode == _LeaderboardMode.elo
        ? '${player.elo} ELO'
        : (player.highestPuckSpeed > 0
            ? '${player.highestPuckSpeed.toStringAsFixed(2)} m/s'
            : '--');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: PukHukTheme.surfaceVariant,
        border: Border(top: BorderSide(color: PukHukTheme.primary, width: 1.5)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Text(
              rank != null ? '#$rank' : '--',
              style: GoogleFonts.orbitron(
                fontWeight: FontWeight.w700,
                color: PukHukTheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                '${player.displayName} (YOU)',
                style: Theme.of(context).textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              metricText,
              style: GoogleFonts.orbitron(
                fontWeight: FontWeight.w700,
                color: PukHukTheme.eloGold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
