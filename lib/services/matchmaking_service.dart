import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/models/player_model.dart';
import 'elo_service.dart';

part 'matchmaking_service.g.dart';

@riverpod
MatchmakingService matchmakingService(Ref ref) =>
    MatchmakingService(Supabase.instance.client);

// ─────────────────────────────────────────────────────────────────────────────
// State emitted by the matchmaking stream
// ─────────────────────────────────────────────────────────────────────────────
enum MatchmakingStatus { idle, searching, found, error, timeout }

class MatchmakingState {
  final MatchmakingStatus status;
  final String? matchId;
  final String? sessionId;
  final String? opponentId;
  final String? errorMessage;
  final Duration waitTime;
  final int currentEloTolerance;

  const MatchmakingState({
    this.status = MatchmakingStatus.idle,
    this.matchId,
    this.sessionId,
    this.opponentId,
    this.errorMessage,
    this.waitTime = Duration.zero,
    this.currentEloTolerance = 150,
  });

  MatchmakingState copyWith({
    MatchmakingStatus? status,
    String? matchId,
    String? sessionId,
    String? opponentId,
    String? errorMessage,
    Duration? waitTime,
    int? currentEloTolerance,
  }) =>
      MatchmakingState(
        status: status ?? this.status,
        matchId: matchId ?? this.matchId,
        sessionId: sessionId ?? this.sessionId,
        opponentId: opponentId ?? this.opponentId,
        errorMessage: errorMessage ?? this.errorMessage,
        waitTime: waitTime ?? this.waitTime,
        currentEloTolerance: currentEloTolerance ?? this.currentEloTolerance,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// MatchmakingService
//
// Flow:
//   1. Player upserts a row into puk_huk_matchmaking_queue
//   2. Periodic timer + Realtime INSERT subscription watch for opponents
//   3. ELO tolerance expands +50 every 15 s (max 500)
//   4. On match: puk_huk_attempt_pair() RPC acquires a Postgres FOR UPDATE
//      lock on the opponent row — prevents double-matching race conditions
//   5. Both players are emitted MatchmakingStatus.found with the sessionId
//
// The ELO string-literal bug from the original Firestore implementation is
// fixed by the puk_huk_resolve_match() RPC, which receives real UUIDs.
// ─────────────────────────────────────────────────────────────────────────────
class MatchmakingService {
  final SupabaseClient _supabase;

  RealtimeChannel? _queueChannel;
  Timer? _toleranceTimer;
  Timer? _waitTimer;
  Timer? _timeoutTimer;
  DateTime? _searchStart;

  static const _toleranceExpandInterval = Duration(seconds: 15);
  static const _toleranceStep = 50;
  static const _maxTolerance = 500;
  static const _searchTimeout = Duration(minutes: 3);

  MatchmakingService(this._supabase);

  // ─────────────────────────────────────────────────────────────────────────
  // Join queue — returns a stream of MatchmakingState updates
  // ─────────────────────────────────────────────────────────────────────────
  Stream<MatchmakingState> joinQueue(PlayerModel player) {
    late final StreamController<MatchmakingState> controller;
    var tolerance = 150;
    _searchStart = DateTime.now();

    void emit(MatchmakingState s) {
      if (!controller.isClosed) controller.add(s);
    }

    Future<void> checkCandidates() async {
      if (controller.isClosed) return;
      try {
        final rows = await _supabase
            .schema('pukhuk')
            .from('matchmaking_queue')
            .select()
            .eq('status', 'searching');

        final candidates = (rows as List)
            .cast<Map<String, dynamic>>()
            .where((r) => r['player_id'] as String != player.uid)
            .map(_CandidateEntry.fromRow)
            .where((c) => EloService.isWithinRange(
                  player.elo,
                  c.elo,
                  tolerance: tolerance,
                ))
            .toList()
          ..sort((a, b) =>
              EloService.matchCompatibility(player.elo, b.elo)
                  .compareTo(EloService.matchCompatibility(player.elo, a.elo)));

        if (candidates.isEmpty) return;

        await _attemptPair(
          player: player,
          opponent: candidates.first,
          emit: emit,
          controller: controller,
        );
      } catch (_) {}
    }

    controller = StreamController<MatchmakingState>.broadcast(
      onListen: () {
        emit(const MatchmakingState(status: MatchmakingStatus.searching));

        _supabase.schema('pukhuk').from('matchmaking_queue').upsert({
          'player_id': player.uid,
          'elo': player.elo,
          'games_played': player.totalGames,
          'status': 'searching',
          'joined_at': DateTime.now().toIso8601String(),
        }).catchError((Object e) {
          emit(MatchmakingState(
            status: MatchmakingStatus.error,
            errorMessage: e.toString(),
          ));
        });

        checkCandidates();

        _toleranceTimer = Timer.periodic(_toleranceExpandInterval, (_) {
          if (tolerance < _maxTolerance) {
            tolerance += _toleranceStep;
            emit(MatchmakingState(
              status: MatchmakingStatus.searching,
              currentEloTolerance: tolerance,
              waitTime: DateTime.now().difference(_searchStart!),
            ));
          }
        });

        _waitTimer = Timer.periodic(const Duration(seconds: 3), (_) {
          emit(MatchmakingState(
            status: MatchmakingStatus.searching,
            currentEloTolerance: tolerance,
            waitTime: DateTime.now().difference(_searchStart!),
          ));
          checkCandidates();
        });

        _timeoutTimer = Timer(_searchTimeout, () {
          _cancelTimers();
          emit(const MatchmakingState(status: MatchmakingStatus.timeout));
          leaveQueue(player.uid);
          controller.close();
        });

        _queueChannel = _supabase.channel('public:puk_huk_game_sessions');
        _queueChannel!.onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'pukhuk',
          table: 'game_sessions',
          callback: (payload) {
            final newRow = payload.newRecord;
            final stateJson = newRow['state'] as Map<String, dynamic>?;
            if (stateJson != null) {
              final scores = stateJson['scores'] as Map<String, dynamic>?;
              if (scores != null && scores.containsKey(player.uid)) {
                _cancelTimers();
                emit(MatchmakingState(
                  status: MatchmakingStatus.found,
                  matchId: newRow['match_id'] as String?,
                  sessionId: newRow['id'] as String?,
                  opponentId: scores.keys.firstWhere((k) => k != player.uid),
                  waitTime: DateTime.now().difference(_searchStart!),
                ));
                controller.close();
              }
            }
          },
        ).subscribe();
      },
      onCancel: () {
        _cancelTimers();
        leaveQueue(player.uid);
        _queueChannel?.unsubscribe();
        _queueChannel = null;
      },
    );

    return controller.stream;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Private 6-Character Invite Rooms
  // ─────────────────────────────────────────────────────────────────────────
  static String generateRoomCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => alphabet[rng.nextInt(alphabet.length)]).join();
  }

  Future<String> createPrivateRoom({String? code}) async {
    final roomCode = (code ?? generateRoomCode()).trim().toUpperCase();
    final res = await _supabase.rpc('pukhuk_create_private_room', params: {
      'p_code': roomCode,
    });
    if (res is Map<String, dynamic> && res['code'] is String) {
      return res['code'] as String;
    }
    return roomCode;
  }

  Future<MatchmakingState> joinPrivateRoom(String code) async {
    final roomCode = code.trim().toUpperCase();
    try {
      final res = await _supabase.rpc('pukhuk_join_private_room', params: {
        'p_code': roomCode,
      });
      final map = res is Map<String, dynamic>
          ? res
          : Map<String, dynamic>.from(res as Map);
      if (map['status'] != 'active' || map['session_id'] == null) {
        return MatchmakingState(
          status: MatchmakingStatus.error,
          errorMessage: (map['error'] as String?) ?? 'Private room unavailable.',
        );
      }
      return MatchmakingState(
        status: MatchmakingStatus.found,
        matchId: map['match_id'] as String?,
        sessionId: map['session_id'] as String?,
        opponentId: map['host_id'] as String?,
      );
    } catch (e) {
      return MatchmakingState(
        status: MatchmakingStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Bot Match Initialization
  // ─────────────────────────────────────────────────────────────────────────
  Future<MatchmakingState> startBotMatch(PlayerModel player) async {
    final id = const Uuid().v4();
    final botId = '00000000-0000-0000-0000-000000000000';

    try {
      await _supabase.schema('pukhuk').from('game_sessions').insert({
        'id': id,
        'match_id': id,
        'state': {
          'status': 'active',
          'turn_number': 1,
          'turn_started_at': DateTime.now().toUtc().toIso8601String(),
          'current_turn_player_id': player.uid,
          'scores': {player.uid: 0, botId: 0},
          'board_state': []
        }
      });

      return MatchmakingState(
        status: MatchmakingStatus.found,
        matchId: id,
        sessionId: id,
        opponentId: botId,
        waitTime: Duration.zero,
      );
    } catch (e) {
      return MatchmakingState(
        status: MatchmakingStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Atomic pairing via Postgres RPC — eliminates double-matching
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> _attemptPair({
    required PlayerModel player,
    required _CandidateEntry opponent,
    required void Function(MatchmakingState) emit,
    required StreamController<MatchmakingState> controller,
  }) async {
    final matchId = const Uuid().v4();
    final sessionId = const Uuid().v4();

    try {
      final success = await _supabase.rpc('attempt_pair', params: {
        'p_my_id': player.uid,
        'p_opponent_id': opponent.playerId,
        'p_match_id': matchId,
        'p_session_id': sessionId,
        'p_my_elo': player.elo,
        'p_opponent_elo': opponent.elo,
      });

      if (success == true) {
        _cancelTimers();
        _queueChannel?.unsubscribe();
        _queueChannel = null;

        emit(MatchmakingState(
          status: MatchmakingStatus.found,
          matchId: matchId,
          sessionId: sessionId,
          opponentId: opponent.playerId,
          waitTime: DateTime.now().difference(_searchStart!),
        ));

        await controller.close();
      }
      // success == false → opponent was taken; keep searching
    } catch (_) {
      // Transient error — keep searching
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Leave queue (cancel search or called on dispose)
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> leaveQueue(String playerId) async {
    _cancelTimers();
    _queueChannel?.unsubscribe();
    _queueChannel = null;
    try {
      await _supabase
          .schema('pukhuk')
          .from('matchmaking_queue')
          .delete()
          .eq('player_id', playerId);
    } catch (_) {}
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Resolve completed match — ELO update via puk_huk_resolve_match RPC
  // Fixes the original string-literal bug: player IDs are real UUIDs here.
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> resolveMatch({
    required String matchId,
    required String winnerId,
    required String loserId,
    required int winnerElo,
    required int loserElo,
    required int winnerGamesPlayed,
    required int loserGamesPlayed,
    required int winnerScore,
    required int loserScore,
  }) async {
    final result = EloService.calculateMatch(
      winnerElo: winnerElo,
      loserElo: loserElo,
      winnerGamesPlayed: winnerGamesPlayed,
      loserGamesPlayed: loserGamesPlayed,
    );

    await _supabase.rpc('resolve_match', params: {
      'p_match_id': matchId,
      'p_winner_id': winnerId,
      'p_loser_id': loserId,
      'p_winner_elo_change': result.winnerEloChange,
      'p_loser_elo_change': result.loserEloChange,
      'p_winner_new_elo': result.winnerNewElo,
      'p_loser_new_elo': result.loserNewElo,
      'p_winner_score': winnerScore,
      'p_loser_score': loserScore,
    });
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Resolve unranked match (e.g. Bot match)
  // ─────────────────────────────────────────────────────────────────────────
  Future<void> resolveUnrankedMatch({
    required String matchId,
    required String winnerId,
    required String loserId,
    required int winnerElo,
    required int loserElo,
    required int winnerGamesPlayed,
    required int loserGamesPlayed,
    required int winnerScore,
    required int loserScore,
  }) async {
    final result = EloService.calculateMatch(
      winnerElo: winnerElo,
      loserElo: loserElo,
      winnerGamesPlayed: winnerGamesPlayed,
      loserGamesPlayed: loserGamesPlayed,
    );

    await _supabase.rpc('resolve_unranked_match', params: {
      'p_match_id': matchId,
      'p_winner_id': winnerId,
      'p_loser_id': loserId,
      'p_winner_elo_change': result.winnerEloChange,
      'p_loser_elo_change': result.loserEloChange,
      'p_winner_new_elo': result.winnerNewElo,
      'p_loser_new_elo': result.loserNewElo,
      'p_winner_score': winnerScore,
      'p_loser_score': loserScore,
    });
  }

  void _cancelTimers() {
    _toleranceTimer?.cancel();
    _waitTimer?.cancel();
    _timeoutTimer?.cancel();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Internal queue candidate model
// ─────────────────────────────────────────────────────────────────────────────
class _CandidateEntry {
  final String playerId;
  final int elo;
  final int gamesPlayed;

  _CandidateEntry({
    required this.playerId,
    required this.elo,
    required this.gamesPlayed,
  });

  factory _CandidateEntry.fromRow(Map<String, dynamic> row) {
    return _CandidateEntry(
      playerId: row['player_id'] as String,
      elo: row['elo'] as int? ?? 1000,
      gamesPlayed: row['games_played'] as int? ?? 0,
    );
  }
}
