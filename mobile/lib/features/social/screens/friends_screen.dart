import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_empty_state.dart';
import 'add_friends_screen.dart';
import 'friends_hub_screen.dart';
import 'private_chat_screen.dart';

/// Dark-themed Chats hub screen matching the PlayZone purple atmospheric UI.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  static const _bgDark = Color(0xFF0E0C1A);
  static const _cardBg = Color(0xFF171426);
  static const _cardBorder = Color(0xFF252238);
  static const _textMuted = Color(0xFF94A3B8);

  List<Map<String, dynamic>> _friends = [];
  bool _isLoading = false;
  bool _showSearch = false;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  StreamSubscription<Map<String, dynamic>>? _chatSub;
  StreamSubscription<Map<String, dynamic>>? _statusSub;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _loadFriends();
    _chatSub =
        SocketService.onChatReceive.listen((_) => _loadFriends(silent: true));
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
    _searchCtrl.dispose();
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

  String _formatChatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(msgDay).inDays;

    if (diffDays == 0) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    if (diffDays == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  Future<void> _openNewGroupSheet() async {
    final created = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NewGroupSheet(friends: _friends),
    );
    if (created != null && created.isNotEmpty && mounted) {
      _loadFriends(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final visibleFriends = q.isEmpty
        ? _friends
        : _friends
            .where((f) =>
                (f['displayName'] as String? ?? '').toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header: "Chats" + 3 circular dark icon buttons
                  Row(
                    children: [
                      const Text(
                        'Chats',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      _DarkHeaderCircleBtn(
                        icon: Icons.person_add_alt_1_outlined,
                        tooltip: 'New group',
                        onTap: _openNewGroupSheet,
                      ),
                      const SizedBox(width: 8),
                      _DarkHeaderCircleBtn(
                        icon: _showSearch
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        tooltip: 'Search Chats',
                        onTap: () {
                          setState(() {
                            _showSearch = !_showSearch;
                            if (!_showSearch) {
                              _searchCtrl.clear();
                              _searchQuery = '';
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      _DarkHeaderCircleBtn(
                        icon: Icons.people_outline_rounded,
                        tooltip: 'Friends',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const FriendsHubScreen(),
                            ),
                          );
                          _loadFriends();
                        },
                      ),
                    ],
                  ),

                  if (_showSearch) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search chats...',
                        hintStyle: const TextStyle(color: _textMuted),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: _textMuted,
                          size: 20,
                        ),
                        filled: true,
                        fillColor: _cardBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // 2. Dark Rounded Conversation Cards
                  Expanded(
                    child: _isLoading && _friends.isEmpty
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFFA78BFA),
                            ),
                          )
                        : visibleFriends.isEmpty
                            ? PZEmptyState(
                                icon: Icons.chat_bubble_outline_rounded,
                                title: 'No chats yet',
                                subtitle:
                                    'Add friends or message players to start chatting!',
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
                                  itemCount: visibleFriends.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final item = visibleFriends[index];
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
                                    final isInvite = rawLastMsg
                                        .startsWith('__ROOM_INVITE__:');
                                    final lastMessage = isInvite
                                        ? 'Room invite'
                                        : rawLastMsg;
                                    final dateLabel = _formatChatDate(
                                      item['lastMsgAt'] as String?,
                                    );

                                    return InkWell(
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
                                      borderRadius: BorderRadius.circular(16),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 11,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _cardBg,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: _cardBorder,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.all(1.5),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: const Color(0xFF4C1D95)
                                                      .withValues(alpha: 0.7),
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: PZAvatar(
                                                initials: initials,
                                                avatarUrl: item['avatarUrl']
                                                    as String?,
                                                size: 50,
                                                isOnline: isOnline,
                                              ),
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
                                                      fontSize: 15.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      if (isInvite) ...[
                                                        const Icon(
                                                          Icons
                                                              .account_balance_rounded,
                                                          size: 13.5,
                                                          color: _textMuted,
                                                        ),
                                                        const SizedBox(width: 5),
                                                      ],
                                                      Expanded(
                                                        child: Text(
                                                          lastMessage,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            color: unread > 0
                                                                ? Colors.white
                                                                : _textMuted,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (dateLabel.isNotEmpty)
                                                  Text(
                                                    dateLabel,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: Color(0xFF64748B),
                                                    ),
                                                  ),
                                                if (unread > 0) ...[
                                                  const SizedBox(height: 6),
                                                  Container(
                                                    constraints:
                                                        const BoxConstraints(
                                                      minWidth: 20,
                                                      minHeight: 20,
                                                    ),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: Color(0xFFF472B6),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    alignment: Alignment.center,
                                                    child: Text(
                                                      '$unread',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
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
    );
  }
}

class _DarkHeaderCircleBtn extends StatelessWidget {
  const _DarkHeaderCircleBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1A172B),
            border: Border.all(color: const Color(0xFF2A263F)),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 19, color: Colors.white),
        ),
      ),
    );
  }
}

class _NewGroupSheet extends StatefulWidget {
  const _NewGroupSheet({required this.friends});

  final List<Map<String, dynamic>> friends;

  @override
  State<_NewGroupSheet> createState() => _NewGroupSheetState();
}

class _NewGroupSheetState extends State<_NewGroupSheet> {
  final TextEditingController _groupNameCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _selectedIds = {};

  late List<Map<String, dynamic>> _friends;
  String _searchQuery = '';
  bool _loadingFriends = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _friends = List<Map<String, dynamic>>.from(widget.friends);
    if (_friends.isEmpty) {
      _refreshFriends();
    }
  }

  @override
  void dispose() {
    _groupNameCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshFriends() async {
    setState(() => _loadingFriends = true);
    try {
      final loaded = await ApiClient.getFriends();
      if (mounted) setState(() => _friends = loaded);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingFriends = false);
    }
  }

  Future<void> _createGroup() async {
    final groupName = _groupNameCtrl.text.trim();
    if (groupName.isEmpty || _selectedIds.isEmpty || _submitting) return;

    setState(() => _submitting = true);
    try {
      await Future.wait(
        _selectedIds.map(
          (friendId) => ApiClient.sendPrivateMessage(
            friendId: friendId,
            content: 'Group invite: "$groupName" — tap to join!',
          ),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(groupName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Group "$groupName" created — invites sent to ${_selectedIds.length} friend${_selectedIds.length == 1 ? '' : 's'}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send invites: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _friends
        : _friends
            .where(
              (f) => (f['displayName'] as String? ?? '')
                  .toLowerCase()
                  .contains(q),
            )
            .toList();

    final canCreate =
        _groupNameCtrl.text.trim().isNotEmpty &&
        _selectedIds.isNotEmpty &&
        !_submitting;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF171424),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF4B4760),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
              child: Row(
                children: [
                  const Text(
                    'New group',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF9E99B0),
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFE07BF3), Color(0xFF8B63F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.people_outline_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: TextField(
                      controller: _groupNameCtrl,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Group name',
                        hintStyle: TextStyle(
                          color: Color(0xFF7D7890),
                          fontSize: 16,
                        ),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: Color(0xFF5D4B8C),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(
                            color: Color(0xFF9C7CF8),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF211E30),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'Search friends',
                    hintStyle: TextStyle(
                      color: Color(0xFF7D7890),
                      fontSize: 14.5,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Color(0xFF7D7890),
                      size: 20,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                'Each friend you pick gets an invite in their chat\n— they join only if they accept.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF9E99B0),
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                '${_selectedIds.length} SELECTED',
                style: const TextStyle(
                  color: Color(0xFF9E99B0),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loadingFriends
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFA78BFA),
                      ),
                    )
                  : filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'No friends found',
                            style: TextStyle(
                              color: Color(0xFF7D7890),
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final friend = filtered[index];
                            final id = friend['id'] as String? ?? '';
                            final name =
                                friend['displayName'] as String? ?? 'Friend';
                            final initials = name.length >= 2
                                ? name.substring(0, 2).toUpperCase()
                                : 'FR';
                            final avatarUrl = friend['avatarUrl'] as String?;
                            final isOnline = friend['isOnline'] == true;
                            final isSelected = _selectedIds.contains(id);

                            return InkWell(
                              onTap: () {
                                if (id.isEmpty) return;
                                setState(() {
                                  if (isSelected) {
                                    _selectedIds.remove(id);
                                  } else {
                                    _selectedIds.add(id);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        PZAvatar(
                                          avatarUrl: avatarUrl,
                                          initials: initials,
                                          size: 46,
                                        ),
                                        if (isOnline)
                                          Positioned(
                                            right: -1,
                                            bottom: -1,
                                            child: Container(
                                              width: 13,
                                              height: 13,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF22C55E),
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFF171424),
                                                  width: 2,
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
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (isOnline) ...[
                                            const SizedBox(height: 2),
                                            const Text(
                                              'Online',
                                              style: TextStyle(
                                                color: Color(0xFF9E99B0),
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isSelected
                                            ? const Color(0xFF8B63F6)
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: isSelected
                                              ? const Color(0xFF8B63F6)
                                              : const Color(0xFF47435A),
                                          width: 1.6,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 15,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: GestureDetector(
                onTap: canCreate ? _createGroup : null,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: canCreate
                        ? const Color(0xFF8B63F6)
                        : const Color(0xFF453B6B),
                  ),
                  alignment: Alignment.center,
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Create group',
                          style: TextStyle(
                            color: canCreate
                                ? Colors.white
                                : const Color(0xFF8A82A8),
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
