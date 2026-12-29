import 'dart:convert';
import 'dart:io';

import 'package:puk_huk/data/models/game_session_model.dart';
import 'package:puk_huk/data/models/player_model.dart';
import 'package:puk_huk/mock/mock_pukhuk_fixtures.dart';

/// Offline sandbox fixture validator & JSON generator.
///
/// Run with: `dart run tool/seed_mock.dart`
/// Performs zero network calls and writes validated fixtures to
/// `build/mock_fixtures/pukhuk_sandbox.json`.
void main(List<String> args) {
  final outputPath = args.isNotEmpty
      ? args.first
      : 'build/mock_fixtures/pukhuk_sandbox.json';

  final bundle = MockPukHukFixtures.toFixtureBundle();

  // Validate round-trip deserialization for GameSessionState.
  final sessionJson = bundle['active_session'] as Map<String, dynamic>;
  final decodedSession = GameSessionState.fromJson(sessionJson);
  if (decodedSession.boardState.length != 6) {
    stderr.writeln(
      'ERROR: Expected 6 pucks in mid-round fixture, got ${decodedSession.boardState.length}.',
    );
    exitCode = 1;
    return;
  }
  if (decodedSession.scores.length != 2) {
    stderr.writeln(
      'ERROR: Expected exactly 2 participants in fixture scores.',
    );
    exitCode = 1;
    return;
  }
  if (decodedSession.lastAction == null) {
    stderr.writeln('ERROR: Expected non-null last_action in fixture.');
    exitCode = 1;
    return;
  }

  // Validate round-trip deserialization for PlayerModel list.
  final playersJson = (bundle['players'] as List).cast<Map<String, dynamic>>();
  for (final row in playersJson) {
    final p = PlayerModel.fromJson(row);
    if (p.uid.isEmpty || p.displayName.isEmpty) {
      stderr.writeln('ERROR: Invalid player fixture row: $row');
      exitCode = 1;
      return;
    }
  }

  // Validate leaderboard ordering.
  final boardJson =
      (bundle['leaderboard'] as List).cast<Map<String, dynamic>>();
  for (var i = 1; i < boardJson.length; i++) {
    final prev = LeaderboardEntry.fromJson(boardJson[i - 1]);
    final curr = LeaderboardEntry.fromJson(boardJson[i]);
    if (prev.elo < curr.elo) {
      stderr.writeln('ERROR: Leaderboard fixture is not sorted by ELO DESC.');
      exitCode = 1;
      return;
    }
  }

  final file = File(outputPath);
  file.parent.createSync(recursive: true);
  final encoder = const JsonEncoder.withIndent('  ');
  file.writeAsStringSync('${encoder.convert(bundle)}\n');

  stdout.writeln(
    'OK: Validated ${playersJson.length} players, '
    '${decodedSession.boardState.length}/8 pucks active session, '
    'and ${(bundle['completed_matches'] as List).length} completed matches.',
  );
  stdout.writeln('Wrote sandbox fixtures to $outputPath');
}
