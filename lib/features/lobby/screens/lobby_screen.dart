import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/puk_huk_theme.dart';
import '../../../data/models/player_model.dart';
import '../../../services/leaderboard_service.dart';
import '../../../services/match_history_service.dart';
import '../../../services/matchmaking_service.dart';
import '../../../widgets/lobby/tournament_bracket_card.dart';

/// Streams active/open tournaments from `pukhuk.tournaments` and refreshes
/// whenever rows are inserted, updated, or deleted.
final activeTournamentsProvider =
    StreamProvider.autoDispose<List<PukHukTournament>>((ref) {
  final controller = StreamController<List<PukHukTournament>>();
  final supabase = Supabase.instance.client;

  Future<void> fetch() async {
    try {
      final rows = await supabase
          .schema('pukhuk')
          .from('tournaments')
          .select()
          .inFilter('status', ['open', 'active'])
          .order('starts_at', ascending: true)
          .limit(10);
      if (!controller.isClosed) {
        controller.add(
          (rows as List)
              .cast<Map<String, dynamic>>()
              .map(PukHukTournament.fromSupabase)
              .toList(),
        );
      }
    } catch (_) {
      if (!controller.isClosed) {
        controller.add(const []);
      }
    }
  }

  fetch();

  final channel = supabase
      .channel('pukhuk_tournaments_live')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'pukhuk',
        table: 'tournaments',
        callback: (_) => fetch(),
      )
      .subscribe();

  ref.onDispose(() {
    supabase.removeChannel(channel);
    controller.close();
  });

  return controller.stream;
});

// ─────────────────────────────────────────────────────────────────────────────
// LobbyScreen — central hub: Ranked Shuffle (ELO), Table Invite (1v1 code),
// Bot Sparring, Active Tournaments, Recent Matches, and Global Leaderboard.
// Layout mirrors War: Second Wind's hub-and-card structure.
// ─────────────────────────────────────────────────────────────────────────────
class LobbyScreen extends ConsumerWidget {
  const LobbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(currentPlayerProvider).value;
    final tournamentsAsync = ref.watch(activeTournamentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('LOBBY'),
        actions: [
          IconButton(
            tooltip: 'Leaderboard',
            icon: const Icon(Icons.leaderboard_outlined),
            onPressed: () => context.push(Routes.leaderboard),
          ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push(Routes.profile),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _PlayerSummaryCard(player: player),
            const SizedBox(height: 20),

            // ── Primary Mode Cards ──────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _ActionTile(
                    icon: Icons.bolt,
                    label: 'RANKED SHUFFLE',
                    subtitle: 'ELO Queue',
                    color: PukHukTheme.primary,
                    onTap: () => context.push(Routes.matchmaking),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.meeting_room_outlined,
                    label: 'TABLE INVITE',
                    subtitle: '1v1 Code',
                    color: PukHukTheme.eloGold,
                    onTap: () => _showPrivateTableDialog(context, ref),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ActionTile(
                    icon: Icons.smart_toy,
                    label: 'BOT SPARRING',
                    subtitle: 'Local AI',
                    color: PukHukTheme.secondary,
                    onTap: () => _startBotMatch(context, ref, player),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.push(Routes.achievements),
                icon: const Icon(Icons.emoji_events_outlined, size: 16),
                label: const Text('ACHIEVEMENTS & SKINS'),
              ),
            ),

            const SizedBox(height: 16),
            Text('ACTIVE TOURNAMENTS', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            tournamentsAsync.when(
              data: (tournaments) => TournamentBracketCard(
                tournaments: tournaments,
                onStartTable: () => _showPrivateTableDialog(context, ref),
              ),
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (_, _) => TournamentBracketCard(
                tournaments: const [],
                onStartTable: () => _showPrivateTableDialog(context, ref),
              ),
            ),

            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('RECENT MATCHES', style: Theme.of(context).textTheme.titleSmall),
                TextButton(
                  onPressed: () => context.push(Routes.matchHistory),
                  child: Text(
                    '>>>',
                    style: GoogleFonts.orbitron(
                      color: PukHukTheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const _MatchHistoryPreview(),

            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('GLOBAL LEADERBOARD', style: Theme.of(context).textTheme.titleSmall),
                TextButton(
                  onPressed: () => context.push(Routes.leaderboard),
                  child: Text(
                    'TOP 50',
                    style: GoogleFonts.orbitron(
                      color: PukHukTheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const _LeaderboardPreview(),
          ],
        ),
      ),
    );
  }

  Future<void> _showPrivateTableDialog(BuildContext context, WidgetRef ref) async {
    final codeController = TextEditingController();
    String? createdCode;
    String? errorMsg;
    bool busy = false;
    bool navigated = false;
    RealtimeChannel? roomChannel;

    Future<void> detachRoomChannel() async {
      final ch = roomChannel;
      roomChannel = null;
      if (ch != null) {
        try {
          await Supabase.instance.client.removeChannel(ch);
        } catch (_) {}
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setState) {
          void handleRoomJoined(String sessionId) {
            if (navigated || !dialogCtx.mounted) return;
            navigated = true;
            unawaited(detachRoomChannel());
            Navigator.pop(dialogCtx);
            if (context.mounted) {
              context.push(Routes.gameWithId(sessionId));
            }
          }

          Future<void> watchHostedRoom(String code) async {
            await detachRoomChannel();
            final supabase = Supabase.instance.client;

            Future<void> checkRoom() async {
              try {
                final row = await supabase
                    .schema('pukhuk')
                    .from('private_rooms')
                    .select('status, session_id')
                    .eq('code', code)
                    .maybeSingle();
                final sessionId = row?['session_id'] as String?;
                if (row?['status'] == 'active' &&
                    sessionId != null &&
                    sessionId.isNotEmpty) {
                  handleRoomJoined(sessionId);
                }
              } catch (_) {}
            }

            roomChannel = supabase
                .channel('private_room_host_$code')
                .onPostgresChanges(
                  event: PostgresChangeEvent.update,
                  schema: 'pukhuk',
                  table: 'private_rooms',
                  filter: PostgresChangeFilter(
                    type: PostgresChangeFilterType.eq,
                    column: 'code',
                    value: code,
                  ),
                  callback: (payload) {
                    final row = payload.newRecord;
                    final sessionId = row['session_id'] as String?;
                    if (row['status'] == 'active' &&
                        sessionId != null &&
                        sessionId.isNotEmpty) {
                      handleRoomJoined(sessionId);
                    }
                  },
                )
                .subscribe();

            await checkRoom();
          }

          return AlertDialog(
            backgroundColor: PukHukTheme.cardBg,
            title: const Text('TABLE INVITE (1V1)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          try {
                            final code = await ref
                                .read(matchmakingServiceProvider)
                                .createPrivateRoom();
                            setState(() => createdCode = code);
                            unawaited(watchHostedRoom(code));
                          } catch (e) {
                            setState(() => errorMsg = e.toString());
                          } finally {
                            if (ctx.mounted) {
                              setState(() => busy = false);
                            }
                          }
                        },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('GENERATE CODE'),
                ),
                if (createdCode != null) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: createdCode!));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Room code copied!')),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: PukHukTheme.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PukHukTheme.eloGold),
                      ),
                      child: Column(
                        children: [
                          Text(
                            createdCode!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.orbitron(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: PukHukTheme.eloGold,
                              letterSpacing: 4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Waiting for opponent to join...',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: codeController,
                  maxLength: 6,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Enter 6-char invite code',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final code = codeController.text.trim().toUpperCase();
                          if (code.length != 6) {
                            setState(() => errorMsg = 'Enter a 6-character code.');
                            return;
                          }
                          setState(() {
                            busy = true;
                            errorMsg = null;
                          });
                          final res = await ref
                              .read(matchmakingServiceProvider)
                              .joinPrivateRoom(code);
                          if (!dialogCtx.mounted) return;
                          if (res.status == MatchmakingStatus.found &&
                              res.sessionId != null) {
                            handleRoomJoined(res.sessionId!);
                          } else {
                            setState(() {
                              busy = false;
                              errorMsg = res.errorMessage ?? 'Unable to join room.';
                            });
                          }
                        },
                  child: const Text('JOIN TABLE'),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(color: PukHukTheme.danger, fontSize: 12),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('CLOSE'),
              ),
            ],
          );
        },
      ),
    );
    await detachRoomChannel();
    codeController.dispose();
  }

  Future<void> _startBotMatch(
    BuildContext context,
    WidgetRef ref,
    PlayerModel? player,
  ) async {
    if (player == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Player profile could not be loaded. Please try logging out and in again.',
          ),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final matchmakingService = ref.read(matchmakingServiceProvider);
    final result = await matchmakingService.startBotMatch(player);

    if (context.mounted) {
      if (Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (result.status == MatchmakingStatus.found) {
        context.push(Routes.gameWithId(result.sessionId!));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start bot match: ${result.errorMessage}')),
        );
      }
    }
  }
}

class _PlayerSummaryCard extends StatelessWidget {
  final PlayerModel? player;
  const _PlayerSummaryCard({required this.player});

  @override
  Widget build(BuildContext context) {
    final elo = player?.elo ?? 1000;
    final tier = player?.tier ?? 'bronze';
    final wins = player?.wins ?? 0;
    final losses = player?.losses ?? 0;
    final name = player?.displayName ?? 'Player';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: PukHukTheme.tierColors[tier] ?? PukHukTheme.primary,
              child: Text(
                name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'P',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.shield, size: 14, color: PukHukTheme.tierColors[tier]),
                      const SizedBox(width: 4),
                      Text(
                        tier.toUpperCase(),
                        style: GoogleFonts.orbitron(
                          fontSize: 11,
                          color: PukHukTheme.tierColors[tier],
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('$wins W - $losses L',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$elo',
                  style: GoogleFonts.orbitron(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: PukHukTheme.eloGold,
                  ),
                ),
                Text('ELO', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: GoogleFonts.orbitron(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                  letterSpacing: 0.8,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardPreview extends ConsumerWidget {
  const _LeaderboardPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streamAsync = ref.watch(globalLeaderboardProvider);

    return Card(
      child: streamAsync.when(
        data: (entries) {
          if (entries.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No ranked players yet.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          }
          final top5 = entries.take(5).toList();
          return Column(
            children: top5
                .map((e) => ListTile(
                      leading: Text(
                        '#${e.rank}',
                        style: GoogleFonts.orbitron(
                          fontWeight: FontWeight.bold,
                          color: e.rank <= 3
                              ? PukHukTheme.eloGold
                              : PukHukTheme.textSecondary,
                        ),
                      ),
                      title: Text(e.displayName),
                      trailing: Text(
                        '${e.elo} ELO',
                        style: GoogleFonts.orbitron(
                          color: PukHukTheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ))
                .toList(),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Error loading leaderboard: $e'),
        ),
      ),
    );
  }
}

class _MatchHistoryPreview extends ConsumerWidget {
  const _MatchHistoryPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(matchHistoryProvider);

    return historyAsync.when(
      data: (items) {
        if (items.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'NO RECENT MATCHES.',
                style: GoogleFonts.orbitron(color: PukHukTheme.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final displayItems = items.take(2).toList();

        return Column(
          children: displayItems.map((item) {
            final scores = item.state.scores;
            final opponentScore = scores[item.opponent.uid] ?? 0;
            final myScore = scores.entries
                .firstWhere(
                  (e) => e.key != item.opponent.uid,
                  orElse: () => const MapEntry('', 0),
                )
                .value;
            final isWinner = myScore > opponentScore;
            final statusText = item.isCompleted
                ? (isWinner ? 'VICTORY' : (myScore == opponentScore ? 'DRAW' : 'DEFEAT'))
                : (item.isMyTurn ? 'YOUR TURN' : 'OPPONENT TURN');

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(
                  color: item.isCompleted ? Colors.transparent : PukHukTheme.primary,
                  width: item.isMyTurn && !item.isCompleted ? 2 : 0,
                ),
              ),
              child: ListTile(
                onTap: () {
                  if (!item.isCompleted) {
                    context.push(Routes.gameWithId(item.sessionId));
                  } else {
                    context.push(Routes.matchHistory);
                  }
                },
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: PukHukTheme.primary,
                  child: Text(
                    item.opponent.displayName.isNotEmpty
                        ? item.opponent.displayName.substring(0, 1).toUpperCase()
                        : 'O',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                title: Text(
                  item.opponent.displayName,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                subtitle: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 10,
                    color: item.isCompleted
                        ? (isWinner ? PukHukTheme.primary : Colors.red)
                        : PukHukTheme.secondary,
                  ),
                ),
                trailing: Text(
                  '$myScore - $opponentScore',
                  style: GoogleFonts.orbitron(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }).toList(),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const Text('Failed to load history.'),
    );
  }
}
