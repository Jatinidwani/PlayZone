import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../profile/screens/profile_view_screen.dart';
import 'private_chat_screen.dart';

/// Dark-themed Friends Hub screen with 3 tabs: Friends | Requests | Find People.
class FriendsHubScreen extends StatefulWidget {
  const FriendsHubScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<FriendsHubScreen> createState() => _FriendsHubScreenState();
}

class _FriendsHubScreenState extends State<FriendsHubScreen> {
  static const _bgDark = Color(0xFF0E0C1A);
  static const _cardBg = Color(0xFF171426);
  static const _cardBorder = Color(0xFF252238);
  static const _textMuted = Color(0xFF94A3B8);
  static const _accentLavender = Color(0xFFA78BFA);

  late int _tabIndex = widget.initialTab.clamp(0, 2);
  late final PageController _pageCtrl = PageController(initialPage: _tabIndex);

  // Friends tab
  List<Map<String, dynamic>> _friends = [];
  bool _loadingFriends = true;

  // Requests tab
  List<Map<String, dynamic>> _incoming = [];
  List<Map<String, dynamic>> _sent = [];
  bool _loadingRequests = true;

  // Find People tab
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _people = [];
  bool _loadingPeople = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadFriends(),
      _loadRequests(),
      _searchPeople(_searchCtrl.text.trim()),
    ]);
  }

  Future<void> _loadFriends() async {
    if (ApiClient.currentUser == null) return;
    if (mounted) setState(() => _loadingFriends = true);
    try {
      final list = await ApiClient.getFriends();
      final mutual = list
          .where((f) => f['friendshipStatus'] == 'accepted')
          .toList();
      if (!mounted) return;
      setState(() {
        _friends = mutual;
        _loadingFriends = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingFriends = false);
    }
  }

  Future<void> _loadRequests() async {
    if (ApiClient.currentUser == null) return;
    if (mounted) setState(() => _loadingRequests = true);
    try {
      final data = await ApiClient.getFriendRequests();
      if (!mounted) return;
      setState(() {
        _incoming = data['incoming'] ?? [];
        _sent = data['sent'] ?? [];
        _loadingRequests = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  Future<void> _searchPeople(String query) async {
    if (ApiClient.currentUser == null) return;
    if (mounted) setState(() => _loadingPeople = true);
    try {
      final list = await ApiClient.searchPlayers(query);
      if (!mounted) return;
      setState(() {
        _people = list;
        _loadingPeople = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPeople = false);
    }
  }

  void _selectTab(int idx) {
    setState(() => _tabIndex = idx);
    _pageCtrl.animateToPage(
      idx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  String _initials(String name) {
    final c = name.trim();
    if (c.length >= 2) return c.substring(0, 2).toUpperCase();
    return c.isEmpty ? 'PZ' : c.toUpperCase();
  }

  Future<void> _respondRequest(String requestId, String action) async {
    try {
      await ApiClient.respondFriendRequest(requestId: requestId, action: action);
      await Future.wait([_loadRequests(), _loadFriends()]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'accept' ? 'Friend request accepted!' : 'Request declined',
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

  Future<void> _cancelSentRequest(String requestId) async {
    try {
      await ApiClient.cancelFriendRequest(requestId);
      await Future.wait([
        _loadRequests(),
        _searchPeople(_searchCtrl.text.trim()),
      ]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _addPerson(int index) async {
    final p = _people[index];
    final targetId = p['id']?.toString() ?? '';
    if (targetId.isEmpty) return;
    try {
      await ApiClient.sendFriendRequest(targetId);
      if (!mounted) return;
      setState(() {
        _people[index] = {...p, 'friendshipStatus': 'pending_sent'};
      });
      _loadRequests();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = ['Friends', 'Requests', 'Find People'];

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Top Header (< Friends)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF1A172B),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Friends',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. 3-Tab Bar (Friends | Requests | Find People)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: List.generate(tabs.length, (i) {
                      final active = i == _tabIndex;
                      return GestureDetector(
                        onTap: () => _selectTab(i),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 26),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                tabs[i],
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? Colors.white : _textMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: active ? 24 : 0,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: _accentLavender,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 10),

                // 3. Swipeable Tab Views
                Expanded(
                  child: PageView(
                    controller: _pageCtrl,
                    onPageChanged: (i) => setState(() => _tabIndex = i),
                    children: [
                      _buildFriendsTab(),
                      _buildRequestsTab(),
                      _buildFindPeopleTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- TAB 1: FRIENDS ---
  Widget _buildFriendsTab() {
    final onlineCount = _friends.where((f) => f['isOnline'] == true).length;

    return RefreshIndicator(
      onRefresh: _loadFriends,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        children: [
          Row(
            children: [
              Text(
                'My Friends (${_friends.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF142923),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF22C55E),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$onlineCount online',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4ADE80),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loadingFriends && _friends.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_friends.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'No friends added yet. Check Find People!',
                  style: TextStyle(color: _textMuted, fontSize: 14),
                ),
              ),
            )
          else
            ..._friends.map((f) {
              final name = f['displayName'] as String? ?? 'Friend';
              final avatarUrl = f['avatarUrl'] as String?;
              final isOnline = f['isOnline'] == true;
              final fid = f['id']?.toString() ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProfileViewScreen(
                              targetUserId: fid,
                              displayName: name,
                              initials: _initials(name),
                              avatarUrl: avatarUrl,
                              userId: f['publicId'] as String? ?? '',
                              level: (f['level'] as num?)?.toInt() ?? 1,
                              isOwnProfile: false,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isOnline
                                ? const Color(0xFF22C55E)
                                : Colors.white24,
                            width: 1.8,
                          ),
                        ),
                        child: PZAvatar(
                          initials: _initials(name),
                          avatarUrl: avatarUrl,
                          size: 46,
                          isOnline: isOnline,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PrivateChatScreen(
                                friendId: fid,
                                friendName: name,
                                friendInitials: _initials(name),
                                friendAvatarUrl: avatarUrl,
                                isOnline: isOnline,
                              ),
                            ),
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: isOnline
                                        ? const Color(0xFF22C55E)
                                        : const Color(0xFF64748B),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isOnline ? 'Online' : 'Offline',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: isOnline
                                        ? const Color(0xFF4ADE80)
                                        : _textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      color: const Color(0xFF1F1B33),
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: _textMuted,
                        size: 20,
                      ),
                      onSelected: (val) {
                        if (val == 'chat') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PrivateChatScreen(
                                friendId: fid,
                                friendName: name,
                                friendInitials: _initials(name),
                                friendAvatarUrl: avatarUrl,
                                isOnline: isOnline,
                              ),
                            ),
                          );
                        } else if (val == 'profile') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProfileViewScreen(
                                targetUserId: fid,
                                displayName: name,
                                initials: _initials(name),
                                avatarUrl: avatarUrl,
                                userId: f['publicId'] as String? ?? '',
                                level: (f['level'] as num?)?.toInt() ?? 1,
                                isOwnProfile: false,
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'chat',
                          child: Text(
                            'Message',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'profile',
                          child: Text(
                            'View Profile',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // --- TAB 2: REQUESTS ---
  Widget _buildRequestsTab() {
    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        children: [
          Text(
            'Requests (${_incoming.length})',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingRequests && _incoming.isEmpty && _sent.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_incoming.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF60A5FA), Color(0xFF4F46E5)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.inbox_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No requests right now.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._incoming.map((r) {
              final name = r['display_name'] as String? ?? 'Player';
              final avatarUrl = r['avatar_url'] as String?;
              final reqId = r['id']?.toString() ?? '';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Row(
                  children: [
                    PZAvatar(
                      initials: _initials(name),
                      avatarUrl: avatarUrl,
                      size: 46,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Lv.${r['level'] ?? 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _respondRequest(reqId, 'reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textMuted,
                        side: const BorderSide(color: _cardBorder),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Reject', style: TextStyle(fontSize: 12.5)),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      onPressed: () => _respondRequest(reqId, 'accept'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accentLavender,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Accept',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 20),
          const Text(
            'Sent',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          if (_sent.isEmpty)
            const Text(
              'No pending sent requests.',
              style: TextStyle(color: _textMuted, fontSize: 13),
            )
          else
            ..._sent.map((r) {
              final name = r['display_name'] as String? ?? 'Player';
              final avatarUrl = r['avatar_url'] as String?;
              final reqId = r['id']?.toString() ?? '';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _accentLavender.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                      ),
                      child: PZAvatar(
                        initials: _initials(name),
                        avatarUrl: avatarUrl,
                        size: 46,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'waiting for an answer',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _cancelSentRequest(reqId),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: const Color(0xFF1F1B33),
                        side: const BorderSide(color: _cardBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // --- TAB 3: FIND PEOPLE ---
  Widget _buildFindPeopleTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          child: TextField(
            controller: _searchCtrl,
            keyboardType: TextInputType.number,
            onChanged: _searchPeople,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search by User ID',
              hintStyle: const TextStyle(color: _textMuted, fontSize: 14),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _textMuted,
                size: 20,
              ),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _accentLavender),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
            'People to meet',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        Expanded(
          child: _loadingPeople && _people.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _people.isEmpty
                  ? const Center(
                      child: Text(
                        'No players found',
                        style: TextStyle(color: _textMuted),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => _searchPeople(_searchCtrl.text.trim()),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                        itemCount: _people.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final p = _people[index];
                          final name = p['displayName'] as String? ?? 'Player';
                          final avatarUrl = p['avatarUrl'] as String?;
                          final isOnline = p['isOnline'] == true;
                          final status =
                              p['friendshipStatus'] as String? ?? 'none';

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: _cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _cardBorder),
                            ),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ProfileViewScreen(
                                          targetUserId: p['id']?.toString(),
                                          displayName: name,
                                          initials: _initials(name),
                                          avatarUrl: avatarUrl,
                                          userId:
                                              p['publicId'] as String? ?? '',
                                          level: (p['level'] as num?)?.toInt() ??
                                              1,
                                          charm: (p['charm'] as num?)?.toInt() ??
                                              0,
                                          squadName: p['squadName'] as String? ??
                                              'PLAYZONE',
                                          signature:
                                              p['signature'] as String? ?? '',
                                          isOwnProfile: false,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isOnline
                                            ? const Color(0xFF22C55E)
                                            : Colors.white24,
                                        width: 1.8,
                                      ),
                                    ),
                                    child: PZAvatar(
                                      initials: _initials(name),
                                      avatarUrl: avatarUrl,
                                      size: 46,
                                      isOnline: isOnline,
                                    ),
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
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isOnline ? 'Online' : 'Offline',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (status == 'none')
                                  ElevatedButton.icon(
                                    onPressed: () => _addPerson(index),
                                    icon: const Icon(Icons.add_rounded, size: 17),
                                    label: const Text(
                                      'Add',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _accentLavender,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status == 'accepted'
                                          ? 'Friends'
                                          : 'Pending',
                                      style: const TextStyle(
                                        color: _textMuted,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
