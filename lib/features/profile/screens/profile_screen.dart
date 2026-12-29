import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/puk_huk_theme.dart';
import '../../../data/models/player_model.dart';
import '../../../models/shot_telemetry.dart';
import '../../../services/player_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ProfileScreen — player stats, ELO, tier badge, win rate, personal bests
// (high/low speed & distance), and chronological match history list.
// ─────────────────────────────────────────────────────────────────────────────
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerAsync = ref.watch(currentPlayerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PROFILE'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
        ],
      ),
      body: playerAsync.when(
        data: (player) {
          if (player == null) {
            return const Center(child: Text('No profile found'));
          }
          return _ProfileBody(player: player);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  final PlayerModel player;
  const _ProfileBody({required this.player});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(playerRepositoryProvider);
    final totalDecided = player.wins + player.losses;
    final winRate = totalDecided > 0
        ? '${((player.wins / totalDecided) * 100).toStringAsFixed(0)}%'
        : '--';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ── Header: avatar + ELO + tier ─────────────────────────────────
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 42,
                backgroundColor:
                    PukHukTheme.tierColors[player.tier] ?? PukHukTheme.primary,
                child: Text(
                  player.displayName.isNotEmpty
                      ? player.displayName.substring(0, 1).toUpperCase()
                      : 'P',
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                player.displayName,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                player.tier.toUpperCase(),
                style: GoogleFonts.orbitron(
                  fontSize: 12,
                  color: PukHukTheme.tierColors[player.tier],
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // ── ELO + record + win rate ────────────────────────────────────
        Row(
          children: [
            Expanded(
              child: _StatBox(
                label: 'ELO',
                value: '${player.elo}',
                color: PukHukTheme.eloGold,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatBox(
                label: 'WINS',
                value: '${player.wins}',
                color: PukHukTheme.success,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatBox(
                label: 'LOSSES',
                value: '${player.losses}',
                color: PukHukTheme.danger,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatBox(
                label: 'WIN RATE',
                value: winRate,
                color: PukHukTheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Text('PERSONAL BESTS', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatBox(
                label: 'HIGHEST SPEED',
                value: ShotTelemetry.formatSpeed(player.highestPuckSpeed),
                color: PukHukTheme.speedHigh,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatBox(
                label: 'LOWEST SPEED',
                value: ShotTelemetry.formatSpeed(player.lowestPuckSpeed),
                color: PukHukTheme.speedLow,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatBox(
                label: 'HIGHEST DISTANCE',
                value: ShotTelemetry.formatDistance(player.longestPuckDistance),
                color: PukHukTheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatBox(
                label: 'LOWEST DISTANCE',
                value: ShotTelemetry.formatDistance(player.lowestPuckDistance),
                color: PukHukTheme.secondary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 28),
        Text('MATCH HISTORY', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),

        StreamBuilder<List<Map<String, dynamic>>>(
          stream: repo.watchMatchHistory(player.uid),
          builder: (context, snapshot) {
            final matches = snapshot.data ?? [];
            if (matches.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'No matches played yet',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              );
            }
            return Column(
              children: matches
                  .map((m) => _MatchHistoryTile(match: m, uid: player.uid))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatBox({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.orbitron(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchHistoryTile extends StatelessWidget {
  final Map<String, dynamic> match;
  final String uid;
  const _MatchHistoryTile({required this.match, required this.uid});

  @override
  Widget build(BuildContext context) {
    final won = match['winner_id'] == uid;
    final winnerScore = (match['winner_score'] as num?)?.toInt() ??
        (match['player1_score_final'] as num?)?.toInt() ??
        0;
    final loserScore = (match['loser_score'] as num?)?.toInt() ??
        (match['player2_score_final'] as num?)?.toInt() ??
        0;
    final myScore = won ? winnerScore : loserScore;
    final oppScore = won ? loserScore : winnerScore;

    final eloChange = won
        ? ((match['winner_elo_change'] as num?)?.toInt() ?? 0)
        : ((match['loser_elo_change'] as num?)?.toInt() ?? 0);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          won ? Icons.arrow_upward : Icons.arrow_downward,
          color: won ? PukHukTheme.success : PukHukTheme.danger,
        ),
        title: Text(won ? 'Victory' : 'Defeat'),
        subtitle: Text(
          '$myScore - $oppScore · ${(match['match_type'] ?? 'ranked').toString().toUpperCase()}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: Text(
          '${eloChange >= 0 ? '+' : ''}$eloChange',
          style: GoogleFonts.orbitron(
            color: eloChange >= 0 ? PukHukTheme.success : PukHukTheme.danger,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
