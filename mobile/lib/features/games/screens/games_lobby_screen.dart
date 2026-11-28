import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_card.dart';
import '../../../core/widgets/pz_primary_button.dart';
import '../../../core/widgets/pz_secondary_button.dart';
import 'ludo_game_screen.dart';

/// Games Lobby connected to real PostgreSQL stats, match history, and Socket.IO matchmaking.
class GamesLobbyScreen extends StatefulWidget {
  const GamesLobbyScreen({super.key});

  @override
  State<GamesLobbyScreen> createState() => _GamesLobbyScreenState();
}

class _GamesLobbyScreenState extends State<GamesLobbyScreen> {
  int _played = 0;
  int _wins = 0;
  int _losses = 0;
  int _winRate = 0;
  List<Map<String, dynamic>> _history = [];

  StreamSubscription<Map<String, dynamic>>? _matchedSub;
  StreamSubscription<Map<String, dynamic>>? _inviteSub;
  bool _isSearchingMatch = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _matchedSub = SocketService.onGameMatched.listen((match) {
      if (!mounted) return;
      if (_isSearchingMatch) {
        _isSearchingMatch = false;
        Navigator.of(context, rootNavigator: true).pop();
      }
      _openMatch(match);
    });

    _inviteSub = SocketService.onGameInvite.listen((invite) {
      if (!mounted) return;
      _showIncomingInvite(invite);
    });
  }

  @override
  void dispose() {
    _matchedSub?.cancel();
    _inviteSub?.cancel();
    super.dispose();
  }

  Future<void> _loadStats() async {
    if (ApiClient.currentUser == null) return;
    try {
      final data = await ApiClient.getGameStats();
      final stats = data['stats'] as Map<String, dynamic>? ?? {};
      final history =
          (data['history'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _played = (stats['played'] as num?)?.toInt() ?? 0;
        _wins = (stats['wins'] as num?)?.toInt() ?? 0;
        _losses = (stats['losses'] as num?)?.toInt() ?? 0;
        _winRate = (stats['winRate'] as num?)?.toInt() ?? 0;
        _history = history;
      });
    } catch (_) {}
  }

  Future<void> _openMatch(Map<String, dynamic> match) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LudoGameScreen(
          gameTitle: 'Ludo 3D • Live Match',
          matchId: match['matchId'] as String?,
          initialMatchData: match,
        ),
      ),
    );
    _loadStats();
  }

  void _startQuickMatch() {
    if (ApiClient.currentUser == null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const LudoGameScreen(gameTitle: 'Ludo 3D • Demo'),
        ),
      );
      return;
    }

    _isSearchingMatch = true;
    SocketService.joinGameQueue('ludo');

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Finding Opponent...'),
          content: const Row(
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Waiting for another player to tap Quick Match...',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _isSearchingMatch = false;
                SocketService.leaveGameQueue();
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  void _showIncomingInvite(Map<String, dynamic> invite) {
    final fromName =
        invite['fromName'] as String? ?? invite['fromUsername'] as String? ?? 'Friend';
    final fromId = invite['fromUserId'] as String? ?? '';
    final initials =
        fromName.length >= 2 ? fromName.substring(0, 2).toUpperCase() : 'FR';

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Game Invite'),
          content: Row(
            children: [
              PZAvatar(initials: initials, size: 46, isOnline: true),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$fromName invited you to play Ludo 3D!',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Decline'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                SocketService.acceptGameInvite(
                  fromUserId: fromId,
                  fromName: fromName,
                  gameType: 'ludo',
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textPrimary,
              ),
              child: const Text('Accept'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Games Lobby',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Win / Loss Stats Summary
                  PZCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _StatItem(label: 'Played', value: '$_played'),
                        _StatItem(
                          label: 'Wins',
                          value: '$_wins',
                          valueColor: AppColors.success,
                        ),
                        _StatItem(
                          label: 'Losses',
                          value: '$_losses',
                          valueColor: AppColors.error,
                        ),
                        _StatItem(
                          label: 'Win Rate',
                          value: '$_winRate%',
                          valueColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Featured Game 1: Ludo 3D
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.5),
                        ),
                        borderRadius:
                            BorderRadius.circular(AppTheme.radiusCard),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Image.asset(
                              'assets/games/ludo_banner.jpg',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    AppColors.background.withValues(alpha: 0.9),
                                    AppColors.primary.withValues(alpha: 0.55),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Ludo 3D Classic',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  '3D Tabletop Board • 4 Players',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: _startQuickMatch,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.background,
                                          foregroundColor:
                                              AppColors.textPrimary,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: const Text(
                                          'Quick Match',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const LudoGameScreen(
                                                gameTitle: 'Ludo 3D • Practice',
                                              ),
                                            ),
                                          );
                                        },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textPrimary,
                                  side: const BorderSide(
                                    color: AppColors.textPrimary,
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                        child: const Text(
                                          'Solo 3D Demo',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Featured Game 2: Jackaroo
                  PZCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.secondary.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.style_rounded,
                                color: AppColors.secondary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Jackaroo',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '4 Players (2v2 Teams) • Strategy Cards',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: PZPrimaryButton(
                                label: 'Play Jackaroo',
                                onPressed: _startQuickMatch,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PZSecondaryButton(
                                label: 'Rules',
                                onPressed: () {
                                  showDialog<void>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      backgroundColor: AppColors.surface,
                                      title: const Text('Jackaroo Quick Rules'),
                                      content: const Text(
                                        '2v2 team board game played with cards. Move all 4 of your marbles into the safe zone first to win!',
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Got it'),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Recent Match History
                  const Text(
                    'Recent Matches',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_history.isEmpty)
                    const PZCard(
                      child: Text(
                        'No matches played yet. Tap Quick Match to play!',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ..._history.map((match) {
                      final isWin = match['isWin'] == true;
                      final gameType =
                          (match['gameType'] as String? ?? 'ludo').toUpperCase();
                      final winner = match['winnerName'] as String? ?? 'Player';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PZCard(
                          child: Row(
                            children: [
                              Icon(
                                isWin
                                    ? Icons.emoji_events_rounded
                                    : Icons.sports_esports_rounded,
                                color: isWin
                                    ? AppColors.warning
                                    : AppColors.textMuted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      gameType,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Winner: $winner',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (isWin
                                          ? AppColors.success
                                          : AppColors.error)
                                      .withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isWin ? 'Won' : 'Lost',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isWin
                                        ? AppColors.success
                                        : AppColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    this.valueColor = AppColors.textPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
