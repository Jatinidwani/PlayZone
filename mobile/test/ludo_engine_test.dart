import 'package:flutter_test/flutter_test.dart';
import 'package:playzone/features/games/logic/ludo_engine.dart';

void main() {
  test('Pawn needs a 6 to exit home base', () {
    final engine = LudoEngine(playerCount: 4);
    final movesOn3 = engine.applyRoll(3);
    expect(movesOn3, isEmpty);
    expect(engine.currentPlayer, 1);

    // Player 1 rolls 6 -> all 4 pawns can exit
    final movesOn6 = engine.applyRoll(6);
    expect(movesOn6, [0, 1, 2, 3]);
    final res = engine.movePawn(0);
    expect(res.moved, isTrue);
    expect(res.bonusTurn, isTrue);
    expect(engine.pawns[1][0], 0);
  });

  test('Three consecutive 6s forfeits turn', () {
    final engine = LudoEngine(playerCount: 4);
    engine.applyRoll(6);
    engine.movePawn(0);
    engine.applyRoll(6);
    engine.movePawn(0);
    final third = engine.applyRoll(6);
    expect(third, isEmpty);
    expect(engine.currentPlayer, 1);
  });

  test('Landing on opponent on non-safe tile captures and grants bonus turn', () {
    final engine = LudoEngine(playerCount: 2);
    // Player 0 pawn at step 15 (global 15, not safe)
    // Player 1 pawn at step 0 (global 13, safe) -> moves 2 to global 15
    engine.pawns[0][0] = 15;
    engine.pawns[1][0] = 0;
    engine.currentPlayer = 1;

    final moves = engine.applyRoll(2);
    expect(moves, contains(0));
    final res = engine.movePawn(0);
    expect(res.capturedOpponent, isTrue);
    expect(res.bonusTurn, isTrue);
    expect(engine.pawns[0][0], -1);
  });

  test('Exact roll required to finish and win when all 4 reach 56', () {
    final engine = LudoEngine(playerCount: 2);
    engine.pawns[0] = [56, 56, 56, 54];
    expect(engine.movablePawns(0, 5), isEmpty);
    expect(engine.movablePawns(0, 2), [3]);

    engine.applyRoll(2);
    final res = engine.movePawn(3);
    expect(res.reachedFinish, isTrue);
    expect(res.winnerIndex, 0);
  });
}
