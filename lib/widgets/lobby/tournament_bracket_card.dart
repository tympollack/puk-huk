import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/puk_huk_theme.dart';

/// Read model for a live tournament row from `pukhuk.tournaments`.
class PukHukTournament {
  final String id;
  final String title;
  final int format; // 4 or 8
  final String status;
  final int maxPlayers;
  final int currentPlayers;
  final DateTime? startsAt;

  const PukHukTournament({
    required this.id,
    required this.title,
    required this.format,
    required this.status,
    required this.maxPlayers,
    required this.currentPlayers,
    this.startsAt,
  });

  factory PukHukTournament.fromSupabase(Map<String, dynamic> row) {
    return PukHukTournament(
      id: (row['id'] ?? '').toString(),
      title: (row['title'] ?? 'Tournament').toString(),
      format: (row['format'] as num?)?.toInt() ?? 4,
      status: (row['status'] ?? 'open').toString(),
      maxPlayers: (row['max_players'] as num?)?.toInt() ?? 4,
      currentPlayers: (row['current_players'] as num?)?.toInt() ?? 0,
      startsAt: row['starts_at'] != null
          ? DateTime.tryParse(row['starts_at'].toString())
          : null,
    );
  }
}

/// Renders active 4/8-player knockout tournament brackets, or an honest empty
/// state when zero tournaments exist (zero fake entries).
class TournamentBracketCard extends StatelessWidget {
  final List<PukHukTournament> tournaments;
  final VoidCallback? onStartTable;

  const TournamentBracketCard({
    super.key,
    required this.tournaments,
    this.onStartTable,
  });

  @override
  Widget build(BuildContext context) {
    if (tournaments.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No active tournaments scheduled — start a 1v1 table',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: PukHukTheme.textSecondary,
                    ),
              ),
              if (onStartTable != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onStartTable,
                  icon: const Icon(Icons.meeting_room_outlined, size: 16),
                  label: const Text('CREATE 1V1 TABLE'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      children: tournaments
          .map(
            (t) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: PukHukTheme.eloGold.withValues(alpha: 0.16),
                  child: const Icon(Icons.emoji_events, color: PukHukTheme.eloGold, size: 20),
                ),
                title: Text(t.title, style: Theme.of(context).textTheme.titleMedium),
                subtitle: Text(
                  '${t.format}-player knockout · ${t.currentPlayers}/${t.maxPlayers} seated',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: PukHukTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PukHukTheme.primary.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    t.status.toUpperCase(),
                    style: GoogleFonts.orbitron(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: PukHukTheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
