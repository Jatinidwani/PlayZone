import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../logic/ludo_engine.dart';

/// 4-Player Ludo screen powered by [LudoEngine] with all 16 pawns,
/// fair rules (6 to exit, safe stars, capture, bonus turn), and smart AI bots.
class LudoGameScreen extends StatefulWidget {
  const LudoGameScreen({
    super.key,
    required this.gameTitle,
    this.matchId,
    this.initialMatchData,
  });

  final String gameTitle;
  final String? matchId;
  final Map<String, dynamic>? initialMatchData;

  @override
  State<LudoGameScreen> createState() => _LudoGameScreenState();
}

class _LudoGameScreenState extends State<LudoGameScreen>
    with SingleTickerProviderStateMixin {
  final _random = Random();
  late final LudoEngine _engine = LudoEngine(playerCount: 4);

  late final AnimationController _diceAnimCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  bool _isMicMuted = true;
  bool _isSpeakerOn = true;
  bool _isAnimatingMove = false;
  int? _animPlayer;
  int? _animPawn;
  int? _animStep;
  List<int> _movablePawns = [];
  String _statusText = 'Tap Dice to Roll!';
  Timer? _botTimer;

  static const _playerColors = [
    Color(0xFFEF4444), // 0: Red (You)
    Color(0xFF16A34A), // 1: Green
    Color(0xFFEAB308), // 2: Yellow
    Color(0xFF2563EB), // 3: Blue
  ];

  late final List<String> _playerNames = [
    ApiClient.currentUser?.displayName ?? 'You',
    'Aarav_Bot',
    'Riya_Bot',
    'Kabir_Bot',
  ];

  @override
  void dispose() {
    _botTimer?.cancel();
    _diceAnimCtrl.dispose();
    super.dispose();
  }

  void _rollDice() {
    if (_isAnimatingMove || _engine.hasRolled || _engine.winnerIndex != null) {
      return;
    }
    if (_engine.currentPlayer != 0) return;

    _performRoll();
  }

  void _performRoll() {
    _diceAnimCtrl.forward(from: 0);
    final dice = _random.nextInt(6) + 1;
    final prevPlayer = _engine.currentPlayer;
    final movable = _engine.applyRoll(dice);

    setState(() {
      _movablePawns = movable;
      if (movable.isEmpty) {
        _statusText =
            '${_playerNames[prevPlayer]} rolled $dice — no moves! Next: ${_playerNames[_engine.currentPlayer]}';
      } else {
        _statusText =
            '${_playerNames[prevPlayer]} rolled $dice! Tap a highlighted pawn.';
      }
    });

    if (movable.isEmpty) {
      _scheduleBotIfNeeded();
    } else if (_engine.currentPlayer != 0) {
      _botTimer = Timer(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        final best = _engine.pickBestBotPawn(movable);
        _movePawn(best);
      });
    }
  }

  Future<void> _movePawn(int pawnIndex) async {
    if (_isAnimatingMove) return;
    final actor = _engine.currentPlayer;
    final oldStep = _engine.pawns[actor][pawnIndex];
    final dice = _engine.lastDice;

    // Step-by-step hopping animation (1 tile at a time!)
    if (oldStep >= 0 && dice > 1) {
      setState(() {
        _isAnimatingMove = true;
        _movablePawns = [];
      });
      for (var s = 1; s < dice; s++) {
        if (!mounted) return;
        setState(() {
          _animPlayer = actor;
          _animPawn = pawnIndex;
          _animStep = oldStep + s;
        });
        await Future<void>.delayed(const Duration(milliseconds: 165));
      }
      if (!mounted) return;
    }

    _animPlayer = null;
    _animPawn = null;
    _animStep = null;
    _isAnimatingMove = false;

    final result = _engine.movePawn(pawnIndex);
    if (!result.moved) return;

    setState(() {
      _movablePawns = [];
      if (result.winnerIndex != null) {
        _statusText = '${_playerNames[result.winnerIndex!]} Wins!';
      } else if (result.capturedOpponent) {
        _statusText =
            '${_playerNames[actor]} captured a pawn! Bonus roll!';
      } else if (result.reachedFinish) {
        _statusText = '${_playerNames[actor]} reached Home! Bonus roll!';
      } else if (result.bonusTurn) {
        _statusText = '${_playerNames[actor]} rolled 6! Roll again!';
      } else {
        _statusText = "${_playerNames[_engine.currentPlayer]}'s Turn";
      }
    });

    if (result.winnerIndex != null) {
      _showWinnerDialog(result.winnerIndex!);
      return;
    }

    _scheduleBotIfNeeded();
  }

  void _scheduleBotIfNeeded() {
    if (_engine.currentPlayer == 0 || _engine.winnerIndex != null) return;
    _botTimer?.cancel();
    _botTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _performRoll();
    });
  }

  void _showWinnerDialog(int winnerIdx) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Ludo Match Finished!'),
        content: Text(
          '${_playerNames[winnerIdx]} won the 4-Player Ludo match!',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).pop();
            },
            child: const Text(
              'Back to Lobby',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  void _showEmojiPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: ['🔥', '😂', '👏', '😎', '👑'].map((emoji) {
            return GestureDetector(
              onTap: () {
                Navigator.pop(ctx);
                if (widget.matchId != null) {
                  SocketService.sendGameReaction(widget.matchId!, emoji);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(milliseconds: 700),
                      content: Text('You reacted $emoji'),
                    ),
                  );
                }
              },
              child: Text(emoji, style: const TextStyle(fontSize: 32)),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p1Name = _playerNames[0];
    final p3Name = _playerNames[2];
    final p1Initials =
        p1Name.length >= 2 ? p1Name.substring(0, 2).toUpperCase() : 'YO';
    final p3Initials =
        p3Name.length >= 2 ? p3Name.substring(0, 2).toUpperCase() : 'OP';
    final canRoll = _engine.currentPlayer == 0 &&
        !_engine.hasRolled &&
        _engine.winnerIndex == null;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/games/ludo_table_bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                Container(color: const Color(0xFF1A120E)),
          ),
          SafeArea(
            child: Column(
              children: [
                // Top Bar: Menu/Back + Coins Pill + Turn Status
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.5),
                            ),
                          ),
                          child: const Icon(
                            Icons.menu_rounded,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.6),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.monetization_on_rounded,
                              size: 18,
                              color: AppColors.warning,
                            ),
                            SizedBox(width: 6),
                            Text(
                              '2500',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Top Players Row (Green & Yellow)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _PlayerBannerPill(
                        name: _playerNames[1],
                        initials: 'AA',
                        isTurn: _engine.currentPlayer == 1,
                        alignRight: false,
                      ),
                      _PlayerBannerPill(
                        name: p3Name,
                        initials: p3Initials,
                        isTurn: _engine.currentPlayer == 2,
                        alignRight: true,
                      ),
                    ],
                  ),
                ),

                // Center 3D Wooden Ludo Board + All 16 Pawns
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final boardSize = constraints.maxWidth;
                            return Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFF6B3414),
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    blurRadius: 28,
                                    spreadRadius: 4,
                                    offset: const Offset(0, 16),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(19),
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: Transform.scale(
                                        scale: 1.30,
                                        child: Image.asset(
                                          'assets/games/ludo_board_3d.jpg',
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            color: const Color(0xFFE8D8C3),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Render all 16 pawns (4 players x 4 pawns)
                                    for (var playerIdx = 0;
                                        playerIdx < 4;
                                        playerIdx++)
                                      for (var pawnIdx = 0;
                                          pawnIdx < 4;
                                          pawnIdx++)
                                        _buildPawnWidget(
                                          boardSize: boardSize,
                                          playerIdx: playerIdx,
                                          pawnIdx: pawnIdx,
                                        ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // Bottom Players Row (Red [You] & Blue)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _PlayerBannerPill(
                        name: p1Name,
                        initials: p1Initials,
                        isTurn: _engine.currentPlayer == 0,
                        alignRight: false,
                      ),
                      _PlayerBannerPill(
                        name: _playerNames[3],
                        initials: 'KB',
                        isTurn: _engine.currentPlayer == 3,
                        alignRight: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Bottom Purple Dock: Speaker, Mic | Center Glowing Dice | Emoji, Chat
                SizedBox(
                  height: 86,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        height: 62,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.55),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            _DockIconButton(
                              icon: _isSpeakerOn
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_rounded,
                              onTap: () =>
                                  setState(() => _isSpeakerOn = !_isSpeakerOn),
                            ),
                            const SizedBox(width: 12),
                            _DockIconButton(
                              icon: _isMicMuted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              onTap: () =>
                                  setState(() => _isMicMuted = !_isMicMuted),
                            ),
                            const Spacer(),
                            _DockIconButton(
                              icon: Icons.emoji_emotions_outlined,
                              onTap: _showEmojiPicker,
                            ),
                            const SizedBox(width: 12),
                            _DockIconButton(
                              icon: Icons.chat_bubble_outline_rounded,
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Quick chat ready!'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      // Center Glowing Rolling Dice Button
                      Positioned(
                        top: 0,
                        child: GestureDetector(
                          onTap: canRoll ? _rollDice : null,
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.primaryGradient,
                              border: Border.all(
                                color: canRoll
                                    ? AppColors.warning
                                    : AppColors.textMuted,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (canRoll
                                          ? AppColors.warning
                                          : AppColors.primary)
                                      .withValues(alpha: 0.6),
                                  blurRadius: 18,
                                ),
                              ],
                            ),
                            child: Center(
                              child: AnimatedBuilder(
                                animation: _diceAnimCtrl,
                                builder: (context, child) {
                                  final t = _diceAnimCtrl.value;
                                  final angle = t * pi * 4;
                                  final scale = 1.0 + sin(t * pi) * 0.25;
                                  return Transform.scale(
                                    scale: scale,
                                    child: Transform.rotate(
                                      angle: angle,
                                      child: child,
                                    ),
                                  );
                                },
                                child: _DiceFace3D(value: _engine.lastDice),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPawnWidget({
    required double boardSize,
    required int playerIdx,
    required int pawnIdx,
  }) {
    final isHopping = _animPlayer == playerIdx && _animPawn == pawnIdx;
    final stepOverride = isHopping ? _animStep : null;
    final (nx, ny) = _engine.pawnNormalizedPos(
      playerIdx,
      pawnIdx,
      stepOverride: stepOverride,
    );
    final isSelectable = !_isAnimatingMove &&
        playerIdx == 0 &&
        _engine.currentPlayer == 0 &&
        _engine.hasRolled &&
        _movablePawns.contains(pawnIdx);

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 145),
      curve: Curves.easeOutBack,
      left: boardSize * nx - 11,
      top: boardSize * ny - (isSelectable ? 26 : 18),
      child: GestureDetector(
        onTap: isSelectable ? () => _movePawn(pawnIdx) : null,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 140),
          scale: isHopping ? 1.28 : (isSelectable ? 1.15 : 1.0),
          child: _Glossy3DPawn(
            color: _playerColors[playerIdx],
            isActive: isSelectable,
          ),
        ),
      ),
    );
  }
}

class _Glossy3DPawn extends StatelessWidget {
  const _Glossy3DPawn({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isActive)
          const Icon(
            Icons.arrow_drop_down_rounded,
            size: 16,
            color: AppColors.success,
          ),
        SizedBox(
          width: 22,
          height: 28,
          child: CustomPaint(
            painter: _PawnPainter(color: color),
          ),
        ),
      ],
    );
  }
}

class _PawnPainter extends CustomPainter {
  const _PawnPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.92),
        width: w * 0.85,
        height: h * 0.18,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    final dark = Color.lerp(color, Colors.black, 0.35)!;
    final light = Color.lerp(color, Colors.white, 0.45)!;

    final bodyPath = Path()
      ..moveTo(w * 0.16, h * 0.88)
      ..quadraticBezierTo(w * 0.5, h * 0.96, w * 0.84, h * 0.88)
      ..lineTo(w * 0.64, h * 0.38)
      ..lineTo(w * 0.36, h * 0.38)
      ..close();

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [light, color, dark],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(bodyPath, bodyPaint);
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final headCenter = Offset(w * 0.5, h * 0.25);
    final headRadius = w * 0.26;
    canvas.drawCircle(
      headCenter,
      headRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [Colors.white, color, dark],
        ).createShader(
          Rect.fromCircle(center: headCenter, radius: headRadius),
        ),
    );
    canvas.drawCircle(
      headCenter,
      headRadius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _PawnPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _DiceFace3D extends StatelessWidget {
  const _DiceFace3D({required this.value});

  final int value;

  static const _pipLayouts = {
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final pips = _pipLayouts[value] ?? const [4];

    return Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFD8D1C7)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 6,
            offset: const Offset(2, 4),
          ),
        ],
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 9,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemBuilder: (_, index) {
          final hasPip = pips.contains(index);
          return Center(
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasPip ? const Color(0xFF1A120E) : Colors.transparent,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlayerBannerPill extends StatelessWidget {
  const _PlayerBannerPill({
    required this.name,
    required this.initials,
    required this.isTurn,
    required this.alignRight,
  });

  final String name;
  final String initials;
  final bool isTurn;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        PZAvatar(
          initials: initials,
          avatarUrl: name == (ApiClient.currentUser?.displayName ?? 'You')
              ? ApiClient.currentUser?.avatarUrl
              : null,
          size: 40,
          isOnline: true,
          isSpeaking: isTurn,
        ),
        const Positioned(
          top: -7,
          left: 10,
          child: Icon(
            Icons.workspace_premium_rounded,
            size: 16,
            color: AppColors.warning,
          ),
        ),
      ],
    );

    final nameChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isTurn ? AppColors.warning : AppColors.border,
          width: isTurn ? 1.8 : 1,
        ),
      ),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: alignRight
          ? [nameChip, const SizedBox(width: 6), avatar]
          : [avatar, const SizedBox(width: 6), nameChip],
    );
  }
}

class _DockIconButton extends StatelessWidget {
  const _DockIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.background.withValues(alpha: 0.35),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.7)),
        ),
        child: Icon(icon, color: AppColors.warning, size: 22),
      ),
    );
  }
}
