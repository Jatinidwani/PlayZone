import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_empty_state.dart';
import 'add_friends_screen.dart';
import 'friend_requests_screen.dart';
import 'private_chat_screen.dart';

/// Chats hub screen connected to real friends, unread counts, and Socket.IO updates.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  List<Map<String, dynamic>> _friends = [];
  bool _isLoading = false;
  StreamSubscription<Map<String, dynamic>>? _chatSub;
  StreamSubscription<Map<String, dynamic>>? _statusSub;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _loadFriends();
    _chatSub = SocketService.onChatReceive.listen((_) => _loadFriends(silent: true));
    _syncTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _loadFriends(silent: true),
    );
    _statusSub = SocketService.onUserStatus.listen((event) {
      final userId = event['userId'];
      final isOnline = event['isOnline'] == true;
      if (!mounted) return;
      setState(() {
        for (final f in _friends) {
          if (f['id'] == userId) {
            f['isOnline'] = isOnline;
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _chatSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }

  Future<void> _loadFriends({bool silent = false}) async {
    if (ApiClient.currentUser == null) return;
    if (!silent) setState(() => _isLoading = true);
    try {
      final friends = await ApiClient.getFriends();
      if (mounted) setState(() => _friends = friends);
    } catch (_) {
    } finally {
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFEEF2FF),
              Color(0xFFF8FAFC),
              Color(0xFFFFFFFF),
            ],
            stops: [0.0, 0.38, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Header (no + icon)
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Chats',
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(
                                    Icons.chat_bubble_rounded,
                                    size: 20,
                                    color: _accentIndigo,
                                  ),
                                ],
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Stay connected with your friends',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          offset: const Offset(0, 40),
                          color: Colors.white,
                          elevation: 8,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: _cardBorder),
                          ),
                          tooltip: 'More Options',
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 24,
                            color: Color(0xFF334155),
                          ),
                          onSelected: (value) async {
                            if (value == 'add_friends') {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AddFriendsScreen(),
                                ),
                              );
                              _loadFriends();
                            } else if (value == 'create_group') {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Create Group coming soon!'),
                                ),
                              );
                            } else if (value == 'requests') {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const FriendRequestsScreen(),
                                ),
                              );
                              _loadFriends();
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem<String>(
                              value: 'add_friends',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_add_rounded,
                                    size: 18,
                                    color: _accentIndigo,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Add Friends',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'create_group',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.group_add_rounded,
                                    size: 18,
                                    color: Color(0xFF059669),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Create Group',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'requests',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.mark_email_unread_outlined,
                                    size: 18,
                                    color: Color(0xFFD97706),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Requests',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 2. Conversations List (Flat rows, no card containers)
                    Expanded(
                      child: _isLoading && _friends.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: _accentIndigo,
                              ),
                            )
                          : _friends.isEmpty
                              ? PZEmptyState(
                                  icon: Icons.chat_bubble_outline_rounded,
                                  title: 'No chats yet',
                                  subtitle:
                                      'Add friends in Discover to start chatting!',
                                  actionLabel: 'Find Friends',
                                  onAction: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const AddFriendsScreen(),
                                      ),
                                    );
                                  },
                                )
                              : RefreshIndicator(
                                  onRefresh: _loadFriends,
                                  child: ListView.separated(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    itemCount: _friends.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      color: _cardBorder.withValues(alpha: 0.7),
                                    ),
                                    itemBuilder: (context, index) {
                                      final item = _friends[index];
                                      final name =
                                          item['displayName'] as String? ??
                                              'Friend';
                                      final initials = name.length >= 2
                                          ? name.substring(0, 2).toUpperCase()
                                          : 'FR';
                                      final unread =
                                          (item['unreadCount'] as num?)
                                                  ?.toInt() ??
                                              0;
                                      final isOnline = item['isOnline'] == true;
                                      final rawLastMsg =
                                          item['lastMessage'] as String? ?? '';
                                      final lastMessage = rawLastMsg
                                              .startsWith('__ROOM_INVITE__:')
                                          ? "I'm having fun in Voice Room, join me."
                                          : rawLastMsg;

                                      return GestureDetector(
                                        onTap: () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => PrivateChatScreen(
                                                friendId: item['id'] as String?,
                                                friendName: name,
                                                friendInitials: initials,
                                                friendAvatarUrl:
                                                    item['avatarUrl'] as String?,
                                                isOnline: isOnline,
                                              ),
                                            ),
                                          );
                                          _loadFriends();
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Row(
                                            children: [
                                              Stack(
                                                clipBehavior: Clip.none,
                                                children: [
                                                  PZAvatar(
                                                    initials: initials,
                                                    avatarUrl: item['avatarUrl']
                                                        as String?,
                                                    size: 52,
                                                    isOnline: isOnline,
                                                  ),
                                                  if (unread > 0)
                                                    Positioned(
                                                      right: -2,
                                                      top: -2,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color:
                                                              AppColors.error,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(10),
                                                        ),
                                                        child: Text(
                                                          '$unread',
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      lastMessage,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: _inkSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
