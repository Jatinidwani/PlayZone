import 'package:material_ui/material_ui.dart';

import '../../core/services/active_room_manager.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/pz_avatar.dart';
import '../profile/screens/user_profile_screen.dart';
import '../social/screens/friends_screen.dart';
import '../voice/screens/voice_room_list_screen.dart';
import '../voice/screens/voice_room_screen.dart';
import 'screens/discover_screen.dart';
import 'screens/home_screen.dart';

/// Main 5-tab navigation shell: Home, Voice, Chats (center), Discover, Profile.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _reopenMinimizedRoom(ActiveRoomSession session) {
    ActiveRoomManager.instance.restore();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomScreen(
          roomId: session.roomId,
          roomCode: session.roomCode,
          roomTitle: session.roomTitle,
          category: session.category,
          isPrivate: session.isPrivate,
          isAdvance: session.isAdvance,
          coverUrl: session.coverUrl,
          backgroundKey: session.backgroundKey,
          roomMode: session.roomMode,
          videoId: session.videoId,
          region: session.region,
          expToday: session.expToday,
          totalExp: session.totalExp,
          membersCount: session.membersCount,
          followersCount: session.followersCount,
          isMember: session.isMember,
          isFollowing: session.isFollowing,
          admins: session.admins,
          announcement: session.announcement,
          banTextChat: session.banTextChat,
          hostId: session.hostId,
          hostName: session.hostName,
          hostAvatarUrl: session.hostAvatarUrl,
          livekitUrl: session.livekitUrl,
          livekitToken: session.livekitToken,
          userRole: session.userRole,
        ),
      ),
    );
  }

  void _confirmExitMinimizedRoom() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsAlignment: MainAxisAlignment.center,
        content: const Text(
          'Exit from the Room?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ActiveRoomManager.instance.exitActiveRoom();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onSwitchTab: _switchTab),
      const VoiceRoomListScreen(),
      const FriendsScreen(),
      const DiscoverScreen(),
      const UserProfileScreen(),
    ];

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
          ListenableBuilder(
            listenable: ActiveRoomManager.instance,
            builder: (context, _) {
              final mgr = ActiveRoomManager.instance;
              final session = mgr.activeRoom;
              if (!mgr.isMinimized || session == null) {
                return const SizedBox.shrink();
              }
              final initials = session.hostName.length >= 2
                  ? session.hostName.substring(0, 2).toUpperCase()
                  : 'RM';
              return Positioned(
                right: 16,
                bottom: 14,
                child: GestureDetector(
                  onTap: () => _reopenMinimizedRoom(session),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 250),
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PZAvatar(
                          initials: initials,
                          avatarUrl: session.hostAvatarUrl,
                          size: 38,
                          isSpeaking: true,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            session.roomTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _confirmExitMinimizedRoom,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFEE2E2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.power_settings_new_rounded,
                              size: 18,
                              color: Color(0xFFEF4444),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _switchTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.mic_none_rounded),
            selectedIcon: Icon(Icons.mic_rounded),
            label: 'Voice',
          ),
          NavigationDestination(
            icon: Badge(
              label: Text('18'),
              backgroundColor: AppColors.error,
              child: Icon(Icons.chat_bubble_outline_rounded),
            ),
            selectedIcon: Badge(
              label: Text('18'),
              backgroundColor: AppColors.error,
              child: Icon(Icons.chat_bubble_rounded),
            ),
            label: 'Chats',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Discover',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
