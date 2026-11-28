import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_card.dart';

/// Daily Tasks & Free Coin Top-Up screen.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _tasks = [
    {
      'id': 'daily_checkin',
      'title': 'Daily Check-In',
      'description': 'Log in to PlayZone today',
      'coins': 100,
      'xp': 30,
      'claimed': false,
    },
    {
      'id': 'voice_hangout',
      'title': 'Voice Room Vibes',
      'description': 'Join or create a Voice Room',
      'coins': 150,
      'xp': 45,
      'claimed': false,
    },
    {
      'id': 'play_ludo',
      'title': 'Ludo Challenger',
      'description': 'Play a 4-player Ludo match',
      'coins': 200,
      'xp': 60,
      'claimed': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    if (ApiClient.currentUser == null) return;
    setState(() => _isLoading = true);
    try {
      final list = await ApiClient.getTasks();
      if (mounted) setState(() => _tasks = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _claim(int index) async {
    final task = _tasks[index];
    if (ApiClient.currentUser == null) {
      setState(() => task['claimed'] = true);
      return;
    }

    try {
      final res = await ApiClient.claimTask(task['id'] as String);
      if (!mounted) return;
      setState(() => task['claimed'] = true);
      final leveledUp = res['leveledUp'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            leveledUp
                ? '+${task['coins']} Coins! LEVEL UP to Lv.${res['level']}!'
                : '+${task['coins']} Coins & +${task['xp']} XP claimed!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _topUp(int amount) async {
    if (ApiClient.currentUser == null) return;
    try {
      await ApiClient.purchaseCoins(amount);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('+$amount Coins added to your wallet!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final coins = ApiClient.currentUser?.coins ?? 2500;
    final level = ApiClient.currentUser?.level ?? 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tasks & Coins',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Wallet Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.monetization_on_rounded,
                    size: 40,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$coins Coins',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Level $level • Complete tasks to earn more!',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Daily Tasks',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (_isLoading)
              const LinearProgressIndicator(color: AppColors.primary),
            ...List.generate(_tasks.length, (index) {
              final task = _tasks[index];
              final claimed = task['claimed'] == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PZCard(
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.task_alt_rounded,
                          color: AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task['title'] as String? ?? 'Task',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '+${task['coins']} Coins • +${task['xp']} XP',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: claimed ? null : () => _claim(index),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: claimed
                              ? AppColors.surfaceElevated
                              : AppColors.primary,
                          foregroundColor: AppColors.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(claimed ? 'Claimed' : 'Claim'),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 20),
            const Text(
              'Coin Packs (Free Test Top-Up)',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PZCard(
                    onTap: () => _topUp(500),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.monetization_on_rounded,
                          color: AppColors.warning,
                          size: 32,
                        ),
                        SizedBox(height: 6),
                        Text(
                          '+500 Coins',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PZCard(
                    onTap: () => _topUp(2000),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          color: AppColors.primary,
                          size: 32,
                        ),
                        SizedBox(height: 6),
                        Text(
                          '+2000 Coins',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
