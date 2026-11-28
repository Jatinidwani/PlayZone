import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../profile/screens/profile_view_screen.dart';

/// White-themed Chat Setting screen for a 1-on-1 conversation.
class ChatSettingsScreen extends StatefulWidget {
  const ChatSettingsScreen({
    super.key,
    required this.friendId,
    required this.friendName,
    required this.friendInitials,
    this.friendAvatarUrl,
  });

  final String friendId;
  final String friendName;
  final String friendInitials;
  final String? friendAvatarUrl;

  @override
  State<ChatSettingsScreen> createState() => _ChatSettingsScreenState();
}

class _ChatSettingsScreenState extends State<ChatSettingsScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  bool _loading = true;
  bool _muteNotifications = false;
  bool _blockGameInvites = false;
  bool _isBlocked = false;

  late String _name = widget.friendName;
  late String? _avatarUrl = widget.friendAvatarUrl;
  String _region = '🇮🇳 India';
  String _publicId = '';
  int _level = 1;
  int _charm = 0;
  String _squadName = 'PLAYZONE';
  String _signature = '';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final data = await ApiClient.fetchChatSettings(widget.friendId);
      if (!mounted) return;
      final peer = data['peer'] as Map<String, dynamic>? ?? {};
      setState(() {
        _muteNotifications = data['muteNotifications'] == true;
        _blockGameInvites = data['blockGameInvites'] == true;
        _isBlocked = data['isBlocked'] == true;
        _name = (peer['displayName'] as String? ?? _name).trim();
        final av = peer['avatarUrl'] as String?;
        if (av != null && av.isNotEmpty) _avatarUrl = av;
        _region = (peer['region'] as String? ?? '🇮🇳 India').trim();
        _publicId = peer['publicId'] as String? ?? '';
        _level = (peer['level'] as num?)?.toInt() ?? 1;
        _charm = (peer['charm'] as num?)?.toInt() ?? 0;
        _squadName = peer['squadName'] as String? ?? 'PLAYZONE';
        _signature = peer['signature'] as String? ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleMute(bool value) async {
    final prev = _muteNotifications;
    setState(() => _muteNotifications = value);
    try {
      await ApiClient.updateChatSettings(
        friendId: widget.friendId,
        muteNotifications: value,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _muteNotifications = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _toggleBlockGameInvites(bool value) async {
    final prev = _blockGameInvites;
    setState(() => _blockGameInvites = value);
    try {
      await ApiClient.updateChatSettings(
        friendId: widget.friendId,
        blockGameInvites: value,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _blockGameInvites = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _toggleBlockUser(bool value) async {
    final prev = _isBlocked;
    setState(() => _isBlocked = value);
    try {
      if (value) {
        await ApiClient.blockUser(widget.friendId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$_name blocked')),
        );
      } else {
        await ApiClient.unblockUser(widget.friendId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$_name unblocked')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBlocked = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _inkPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Chat Setting',
          style: TextStyle(
            color: _inkPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: _border.withValues(alpha: 0.9)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Clickable User Profile Card
                InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProfileViewScreen(
                          targetUserId: widget.friendId,
                          displayName: _name,
                          initials: widget.friendInitials,
                          avatarUrl: _avatarUrl,
                          userId: _publicId,
                          level: _level,
                          charm: _charm,
                          squadName: _squadName,
                          signature: _signature,
                          isOwnProfile: false,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _border),
                    ),
                    child: Row(
                      children: [
                        PZAvatar(
                          initials: widget.friendInitials,
                          avatarUrl: _avatarUrl,
                          size: 56,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: _inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _region,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: _inkSecondary,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Settings Options Card
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text(
                          'Mute notification',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: _inkPrimary,
                          ),
                        ),
                        value: _muteNotifications,
                        activeThumbColor: _accentIndigo,
                        onChanged: _toggleMute,
                      ),
                      Divider(height: 1, color: _border.withValues(alpha: 0.7)),
                      SwitchListTile(
                        title: const Text(
                          'Block his/her game invitation',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: _inkPrimary,
                          ),
                        ),
                        value: _blockGameInvites,
                        activeThumbColor: _accentIndigo,
                        onChanged: _toggleBlockGameInvites,
                      ),
                      Divider(height: 1, color: _border.withValues(alpha: 0.7)),
                      SwitchListTile(
                        title: const Text(
                          'Block',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                        value: _isBlocked,
                        activeThumbColor: const Color(0xFFEF4444),
                        onChanged: _toggleBlockUser,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Report this user (Coming soon)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _border),
                  ),
                  child: ListTile(
                    title: const Text(
                      'Report this user',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _inkPrimary,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: _inkSecondary,
                    ),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Report this user coming soon!'),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
