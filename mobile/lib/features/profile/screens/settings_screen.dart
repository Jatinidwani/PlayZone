import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_card.dart';
import '../../auth/screens/login_screen.dart';

/// Account, privacy, audio, and notification settings screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _allowFriendRequests =
      ApiClient.currentUser?.allowFriendRequests ?? true;
  late bool _friendsOnlyInvites =
      ApiClient.currentUser?.friendsOnlyInvites ?? false;
  late bool _showOnlineStatus =
      ApiClient.currentUser?.showOnlineStatus ?? true;
  bool _autoMuteOnJoin = true;
  bool _inAppSounds = true;

  Future<void> _savePrivacy() async {
    if (ApiClient.currentUser == null) return;
    try {
      await ApiClient.updatePrivacy(
        allowFriendRequests: _allowFriendRequests,
        friendsOnlyInvites: _friendsOnlyInvites,
        showOnlineStatus: _showOnlineStatus,
      );
    } catch (_) {}
  }

  Future<void> _openBlockedUsers() async {
    List<Map<String, dynamic>> blocked = [];
    try {
      blocked = await ApiClient.getBlockedUsers();
    } catch (_) {}
    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Blocked Users',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (blocked.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No blocked users.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ...List.generate(blocked.length, (i) {
                      final u = blocked[i];
                      final name = u['display_name'] as String? ??
                          'ID: ${u['public_id'] ?? 'User'}';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(name),
                        trailing: TextButton(
                          onPressed: () async {
                            await ApiClient.unblockUser(u['id'] as String);
                            setSheetState(() => blocked.removeAt(i));
                          },
                          child: const Text(
                            'Unblock',
                            style: TextStyle(color: AppColors.primary),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmLogout() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out of PlayZone?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await ApiClient.logout();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
            child: const Text(
              'Log Out',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Privacy & Safety',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            PZCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Allow Friend Requests'),
                    value: _allowFriendRequests,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) {
                      setState(() => _allowFriendRequests = v);
                      _savePrivacy();
                    },
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  SwitchListTile(
                    title: const Text('Friends-Only Game Invites'),
                    value: _friendsOnlyInvites,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) {
                      setState(() => _friendsOnlyInvites = v);
                      _savePrivacy();
                    },
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  SwitchListTile(
                    title: const Text('Show Online Status'),
                    value: _showOnlineStatus,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) {
                      setState(() => _showOnlineStatus = v);
                      _savePrivacy();
                    },
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  ListTile(
                    title: const Text('Blocked Users'),
                    subtitle: const Text(
                      'Manage & unblock users',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                    onTap: _openBlockedUsers,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Voice & Notifications',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            PZCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Auto-Mute Mic on Room Join'),
                    value: _autoMuteOnJoin,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) => setState(() => _autoMuteOnJoin = v),
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  SwitchListTile(
                    title: const Text('In-App Notification Sounds'),
                    value: _inAppSounds,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) => setState(() => _inAppSounds = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _confirmLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text(
                'Log Out',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
