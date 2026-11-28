/// Fair 4-player Ludo game rules & state engine.
///
/// Pawn progress values:
/// - `-1`: Inside home base
/// - `0..50`: On the 52-tile shared outer track (relative to player's start)
/// - `51..55`: On the player's private 5-tile home stretch
/// - `56`: Reached center finish triangle
class LudoEngine {
  LudoEngine({int playerCount = 4})
      : assert(playerCount >= 2 && playerCount <= 4),
        pawns = List.generate(playerCount, (_) => [-1, -1, -1, -1]);

  /// 4 pawns per player.
  final List<List<int>> pawns;

  int currentPlayer = 0;
  int lastDice = 6;
  bool hasRolled = false;
  int consecutiveSixes = 0;
  int? winnerIndex;

  static const int finishStep = 56;

  /// Clockwise 52-tile outer track on a 15x15 Ludo grid (gx, gz).
  static const List<(int, int)> outerPath = [
    (6, 13), (6, 12), (6, 11), (6, 10), (6, 9), // 0..4 (Red start = 0)
    (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8), // 5..10 (Star = 8)
    (0, 7), (0, 6), // 11..12
    (1, 6), (2, 6), (3, 6), (4, 6), (5, 6), // 13..17 (Green start = 13)
    (6, 5), (6, 4), (6, 3), (6, 2), (6, 1), (6, 0), // 18..23 (Star = 21)
    (7, 0), (8, 0), // 24..25
    (8, 1), (8, 2), (8, 3), (8, 4), (8, 5), // 26..30 (Yellow start = 26)
    (9, 6), (10, 6), (11, 6), (12, 6), (13, 6), (14, 6), // 31..36 (Star = 34)
    (14, 7), (14, 8), // 37..38
    (13, 8), (12, 8), (11, 8), (10, 8), (9, 8), // 39..43 (Blue start = 39)
    (8, 9), (8, 10), (8, 11), (8, 12), (8, 13), (8, 14), // 44..49 (Star = 47)
    (7, 14), (6, 14), // 50..51
  ];

  static const List<int> startOffsets = [0, 13, 26, 39];
  static const Set<int> safeOuterIndices = {0, 8, 13, 21, 26, 34, 39, 47};

  static const double _boardZoom = 1.30;

  static (double, double) _applyZoom(double x, double y) {
    return (0.5 + (x - 0.5) * _boardZoom, 0.5 + (y - 0.5) * _boardZoom);
  }

  /// Direct normalized (x, y) coordinates calibrated to ludo_board_3d.jpg circular pads.
  static const List<List<(double, double)>> homeBaseNormalizedPads = [
    // Player 0: Red (Bottom-Left)
    [(0.232, 0.676), (0.314, 0.676), (0.232, 0.752), (0.314, 0.752)],
    // Player 1: Green (Top-Left)
    [(0.232, 0.228), (0.312, 0.228), (0.232, 0.304), (0.312, 0.304)],
    // Player 2: Yellow (Top-Right)
    [(0.680, 0.228), (0.760, 0.228), (0.680, 0.304), (0.760, 0.304)],
    // Player 3: Blue (Bottom-Right)
    [(0.684, 0.676), (0.766, 0.676), (0.684, 0.752), (0.766, 0.752)],
  ];

  static const List<List<(int, int)>> homeStretchPaths = [
    // Player 0: Red (upwards to center)
    [(7, 13), (7, 12), (7, 11), (7, 10), (7, 9), (7, 8)],
    // Player 1: Green (rightwards to center)
    [(1, 7), (2, 7), (3, 7), (4, 7), (5, 7), (6, 7)],
    // Player 2: Yellow (downwards to center)
    [(7, 1), (7, 2), (7, 3), (7, 4), (7, 5), (7, 6)],
    // Player 3: Blue (leftwards to center)
    [(13, 7), (12, 7), (11, 7), (10, 7), (9, 7), (8, 7)],
  ];

  /// Converts a player's pawn progress to a global outer track index (0..51),
  /// or `null` if the pawn is in home base or home stretch.
  int? globalTrackIndex(int playerIndex, int step) {
    if (step < 0 || step > 50) return null;
    return (startOffsets[playerIndex] + step) % outerPath.length;
  }

  /// Maps 15x15 grid coordinates (0..15) onto the 3D perspective board image.
  static (double, double) _projectToImage(double gx, double gz) {
    final tY = gz / 15.0;
    final y = 0.178 + tY * 0.648;
    final leftEdge = 0.158 - tY * 0.022;
    final rightEdge = 0.842 + tY * 0.022;
    final x = leftEdge + (gx / 15.0) * (rightEdge - leftEdge);
    return _applyZoom(x, y);
  }

  /// Returns normalized (0..1, 0..1) image coordinates for rendering a pawn.
  (double, double) pawnNormalizedPos(
    int playerIndex,
    int pawnIndex, {
    int? stepOverride,
  }) {
    final step = stepOverride ?? pawns[playerIndex][pawnIndex];
    if (step < 0) {
      final (bx, by) = homeBaseNormalizedPads[playerIndex][pawnIndex];
      return _applyZoom(bx, by);
    }
    if (step <= 50) {
      final (gx, gz) = outerPath[globalTrackIndex(playerIndex, step)!];
      return _projectToImage(gx + 0.5, gz + 0.5);
    }
    final stretchIdx = (step - 51).clamp(0, 5);
    final (gx, gz) = homeStretchPaths[playerIndex][stretchIdx];
    return _projectToImage(gx + 0.5, gz + 0.5);
  }

  /// Applies a dice roll (`1..6`) for [currentPlayer].
  /// Returns indices of pawns that can legally move, or empty if turn passes.
  List<int> applyRoll(int dice) {
    assert(dice >= 1 && dice <= 6);
    if (winnerIndex != null) return const [];

    lastDice = dice;
    if (dice == 6) {
      consecutiveSixes++;
      if (consecutiveSixes >= 3) {
        consecutiveSixes = 0;
        hasRolled = false;
        _advanceTurn();
        return const [];
      }
    } else {
      consecutiveSixes = 0;
    }

    hasRolled = true;
    final movable = movablePawns(currentPlayer, dice);
    if (movable.isEmpty) {
      hasRolled = false;
      _advanceTurn();
    }
    return movable;
  }

  /// Returns pawn indices (`0..3`) for [playerIndex] that can legally move by [dice].
  List<int> movablePawns(int playerIndex, int dice) {
    final result = <int>[];
    for (var i = 0; i < 4; i++) {
      final step = pawns[playerIndex][i];
      if (step == finishStep) continue;
      if (step == -1) {
        if (dice == 6) result.add(i);
      } else if (step + dice <= finishStep) {
        result.add(i);
      }
    }
    return result;
  }

  /// Moves [pawnIndex] for [currentPlayer] by [lastDice].
  /// Handles captures, bonus turns, and win detection.
  MoveResult movePawn(int pawnIndex) {
    if (!hasRolled || winnerIndex != null) {
      return const MoveResult(moved: false);
    }

    final valid = movablePawns(currentPlayer, lastDice);
    if (!valid.contains(pawnIndex)) {
      return const MoveResult(moved: false);
    }

    final oldStep = pawns[currentPlayer][pawnIndex];
    final newStep = oldStep == -1 ? 0 : oldStep + lastDice;
    pawns[currentPlayer][pawnIndex] = newStep;

    var capturedOpponent = false;
    final landedGlobal = globalTrackIndex(currentPlayer, newStep);
    if (landedGlobal != null && !safeOuterIndices.contains(landedGlobal)) {
      for (var opp = 0; opp < pawns.length; opp++) {
        if (opp == currentPlayer) continue;
        for (var p = 0; p < 4; p++) {
          final oppGlobal = globalTrackIndex(opp, pawns[opp][p]);
          if (oppGlobal == landedGlobal) {
            pawns[opp][p] = -1;
            capturedOpponent = true;
          }
        }
      }
    }

    final reachedFinish = newStep == finishStep;
    final won = pawns[currentPlayer].every((s) => s == finishStep);
    if (won) {
      winnerIndex = currentPlayer;
    }

    final bonusTurn =
        !won && (lastDice == 6 || capturedOpponent || reachedFinish);

    hasRolled = false;
    if (!won && !bonusTurn) {
      consecutiveSixes = 0;
      _advanceTurn();
    }

    return MoveResult(
      moved: true,
      capturedOpponent: capturedOpponent,
      reachedFinish: reachedFinish,
      bonusTurn: bonusTurn,
      winnerIndex: winnerIndex,
    );
  }

  /// Picks a smart pawn index for AI bot turns.
  int pickBestBotPawn(List<int> validPawns) {
    // 1. Prefer capturing an opponent
    for (final idx in validPawns) {
      final cur = pawns[currentPlayer][idx];
      final next = cur == -1 ? 0 : cur + lastDice;
      final g = globalTrackIndex(currentPlayer, next);
      if (g != null && !safeOuterIndices.contains(g)) {
        for (var opp = 0; opp < pawns.length; opp++) {
          if (opp == currentPlayer) continue;
          for (var p = 0; p < 4; p++) {
            if (globalTrackIndex(opp, pawns[opp][p]) == g) return idx;
          }
        }
      }
    }
    // 2. Prefer exiting home base on 6
    for (final idx in validPawns) {
      if (pawns[currentPlayer][idx] == -1) return idx;
    }
    // 3. Advance the furthest pawn
    validPawns.sort((a, b) => pawns[currentPlayer][b].compareTo(pawns[currentPlayer][a]));
    return validPawns.first;
  }

  void _advanceTurn() {
    currentPlayer = (currentPlayer + 1) % pawns.length;
  }
}

class MoveResult {
  const MoveResult({
    required this.moved,
    this.capturedOpponent = false,
    this.reachedFinish = false,
    this.bonusTurn = false,
    this.winnerIndex,
  });

  final bool moved;
  final bool capturedOpponent;
  final bool reachedFinish;
  final bool bonusTurn;
  final int? winnerIndex;
}
