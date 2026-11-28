import 'package:material_ui/material_ui.dart';

import '../../../core/services/active_room_manager.dart';
import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../voice/screens/voice_room_screen.dart';

/// Shared demo BFF card used in both ProfileViewScreen and MyBffScreen.
class BffDemoCard extends StatelessWidget {
  const BffDemoCard({
    super.key,
    required this.levelLabel,
    required this.icon,
    required this.badgeIcon,
    required this.colors,
    required this.initials,
    this.friendName,
    this.onTap,
  });

  final String levelLabel;
  final IconData icon;
  final IconData badgeIcon;
  final List<Color> colors;
  final String initials;
  final String? friendName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 152,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.24),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(10),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(badgeIcon, size: 12, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    levelLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Icon(icon, size: 38, color: Colors.white.withValues(alpha: 0.95)),
            const Spacer(),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: colors.last,
                  ),
                ),
              ),
            ),
            SizedBox(height: friendName != null ? 4 : 10),
            if (friendName != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  friendName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}

/// Demo My BFF screen opened by tapping BFF section or BFF cards on ProfileViewScreen.
class MyBffScreen extends StatelessWidget {
  const MyBffScreen({super.key});

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: _inkPrimary,
                      ),
                    ),
                    const Text(
                      'My BFF',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('BFF feature demo — full system coming soon!'),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.help_outline_rounded,
                        color: _inkPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No pending BFF requests'),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.assignment_ind_outlined,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFCF5),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFEBD9B4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              child: BffDemoCard(
                                levelLabel: 'LV3',
                                badgeIcon: Icons.extension_rounded,
                                icon: Icons.auto_awesome_rounded,
                                colors: [Color(0xFF9381FF), Color(0xFF6C63FF)],
                                initials: 'HA',
                                friendName: 'Haniya',
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: BffDemoCard(
                                levelLabel: 'LV2',
                                badgeIcon: Icons.extension_rounded,
                                icon: Icons.weekend_rounded,
                                colors: [Color(0xFFA78BFA), Color(0xFF7C3AED)],
                                initials: 'HR',
                                friendName: 'Haru ⚡',
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: BffDemoCard(
                                levelLabel: 'LV1',
                                badgeIcon: Icons.favorite_rounded,
                                icon: Icons.send_rounded,
                                colors: [Color(0xFF7DD3FC), Color(0xFF3B82F6)],
                                initials: 'DV',
                                friendName: 'Deva ✨',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(color: Color(0xFFEBD9B4), height: 1),
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('BFF slot unlock coming soon!'),
                              ),
                            );
                          },
                          child: Container(
                            width: 112,
                            height: 146,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF7E8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFEBD9B4),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xFFF3E5C8),
                                  ),
                                  child: const Icon(
                                    Icons.lock_rounded,
                                    size: 20,
                                    color: Color(0xFFB5945B),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Tap to unlock more slots for your BFF',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.3,
                                    color: _inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Demo Guard Ranking screen opened from ProfileViewScreen's Guard row.
class GuardRankingScreen extends StatelessWidget {
  const GuardRankingScreen({
    super.key,
    required this.displayName,
    required this.initials,
    this.avatarUrl,
  });

  final String displayName;
  final String initials;
  final String? avatarUrl;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);

  static const _listGuards = [
    ('4', 'VAANI', 'GV', 5483),
    ('5', 'Haniya', 'HA', 4256),
    ('6', 'Inayat', 'IN', 3599),
    ('7', 'Aarav', 'AA', 3014),
    ('8', 'Deva', 'DV', 2422),
  ];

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 30,
                        color: _inkPrimary,
                      ),
                    ),
                    const Text(
                      'Guard',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Guard system demo — full ranking coming soon!'),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.help_outline_rounded,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Row(
                        children: [
                          PZAvatar(
                            initials: initials,
                            avatarUrl: avatarUrl,
                            size: 46,
                            isOnline: false,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              displayName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: _inkPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Guard Ranking',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: const [
                        Expanded(
                          child: _GuardPodiumCard(
                            name: 'Haru ⚡',
                            initials: 'HR',
                            score: '7518',
                            bgColor: Color(0xFFF1F5F9),
                            borderColor: Color(0xFFCBD5E1),
                            crownColor: Color(0xFF94A3B8),
                            height: 146,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _GuardPodiumCard(
                            name: 'Haniya',
                            initials: 'HA',
                            score: '56234',
                            bgColor: Color(0xFFFEF9C3),
                            borderColor: Color(0xFFFACC15),
                            crownColor: Color(0xFFEAB308),
                            height: 166,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _GuardPodiumCard(
                            name: 'Toxic 🍷',
                            initials: 'TX',
                            score: '5690',
                            bgColor: Color(0xFFFFF1F2),
                            borderColor: Color(0xFFFDA4AF),
                            crownColor: Color(0xFFF97316),
                            height: 140,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ..._listGuards.map(
                      (g) => Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFF1F5F9)),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(
                                g.$1,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: _inkPrimary,
                                ),
                              ),
                            ),
                            PZAvatar(
                              initials: g.$3,
                              size: 42,
                              isOnline: false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                g.$2,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _inkPrimary,
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${g.$4}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFE11D48),
                                  ),
                                ),
                                const Text(
                                  'Guard',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuardPodiumCard extends StatelessWidget {
  const _GuardPodiumCard({
    required this.name,
    required this.initials,
    required this.score,
    required this.bgColor,
    required this.borderColor,
    required this.crownColor,
    required this.height,
  });

  final String name;
  final String initials;
  final String score;
  final Color bgColor;
  final Color borderColor;
  final Color crownColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.workspace_premium_rounded, size: 18, color: crownColor),
          const SizedBox(height: 4),
          PZAvatar(initials: initials, size: 46, isOnline: false),
          const Spacer(),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            score,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFFE11D48),
            ),
          ),
        ],
      ),
    );
  }
}

/// Advanced Room list screen opened from ProfileViewScreen's Advanced Room row.
class UserAdvancedRoomsScreen extends StatefulWidget {
  const UserAdvancedRoomsScreen({super.key, this.userId = 'me'});

  final String userId;

  @override
  State<UserAdvancedRoomsScreen> createState() =>
      _UserAdvancedRoomsScreenState();
}

class _UserAdvancedRoomsScreenState extends State<UserAdvancedRoomsScreen> {
  Map<String, dynamic>? _myRoom;
  List<Map<String, dynamic>> _joinedRooms = [];
  bool _loading = true;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient.getUserAdvanceRooms(widget.userId);
      if (!mounted) return;
      setState(() {
        _myRoom = res['myRoom'] as Map<String, dynamic>?;
        _joinedRooms = ((res['joinedRooms'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enterRoom(Map<String, dynamic> roomSummary) async {
    final roomId = roomSummary['id']?.toString() ?? '';
    if (roomId.isEmpty) return;
    if (!await ActiveRoomManager.instance.confirmSwitchRoomIfNeeded(
      context,
      targetRoomId: roomId,
    )) {
      return;
    }
    if (!mounted) return;

    try {
      Map<String, dynamic> joinData;
      try {
        joinData = await ApiClient.joinVoiceRoom(roomId);
      } catch (e) {
        if (!e.toString().contains('Invalid room PIN') || !mounted) rethrow;
        final pinCtrl = TextEditingController();
        final pin = await showDialog<String>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            backgroundColor: Colors.white,
            title: const Text('Private Room'),
            content: TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Room PIN',
                hintText: 'Enter 4-digit PIN',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx, pinCtrl.text.trim()),
                child: const Text('Join'),
              ),
            ],
          ),
        );
        if (pin == null || pin.isEmpty) return;
        joinData = await ApiClient.joinVoiceRoom(roomId, pin: pin);
      }

      if (!mounted) return;
      final roomMap = joinData['room'] as Map<String, dynamic>? ?? {};
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceRoomScreen(
            roomId: roomMap['id'] as String? ?? roomId,
            roomCode: roomMap['roomCode'] as String?,
            roomTitle: roomMap['title'] as String? ??
                roomSummary['title'] as String? ??
                'Voice Room',
            category: roomMap['category'] as String? ??
                roomSummary['category'] as String? ??
                'Friends',
            isPrivate: roomMap['isPrivate'] == true,
            isAdvance: roomMap['isAdvance'] == true,
            coverUrl: roomMap['coverUrl'] as String? ?? '',
            backgroundKey: roomMap['backgroundKey'] as String? ?? 'brief',
            roomMode: roomMap['roomMode'] as String? ?? 'normal',
            videoId: roomMap['videoId'] as String? ?? '',
            region: roomMap['region'] as String? ?? 'India',
            expToday: (roomMap['expToday'] as num?)?.toInt() ?? 0,
            totalExp: (roomMap['totalExp'] as num?)?.toInt() ?? 0,
            membersCount: (roomMap['membersCount'] as num?)?.toInt() ?? 0,
            followersCount: (roomMap['followersCount'] as num?)?.toInt() ?? 0,
            isMember: roomMap['isMember'] == true,
            isFollowing: roomMap['isFollowing'] == true,
            admins: ((roomMap['admins'] as List<dynamic>?) ?? const [])
                .cast<Map<String, dynamic>>(),
            announcement: roomMap['announcement'] as String? ??
                'Welcome to the room! Be respectful and have fun.',
            banTextChat: roomMap['banTextChat'] == true,
            hostId: roomMap['hostId'] as String?,
            hostName: roomMap['hostName'] as String? ?? 'Host',
            hostAvatarUrl: roomMap['hostAvatarUrl'] as String?,
            livekitUrl: joinData['livekitUrl'] as String?,
            livekitToken: joinData['token'] as String?,
            userRole: joinData['role'] as String? ?? 'member',
          ),
        ),
      );
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final myTitle = _myRoom?['title'] as String? ?? 'My Advance Room';
    final myCategory = _myRoom?['category'] as String? ?? 'Friends';
    final myCover = ApiClient.resolveImageUrl(_myRoom?['coverUrl'] as String?);
    final myMembers = (_myRoom?['membersCount'] as num?)?.toInt() ?? 0;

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 30,
                        color: _inkPrimary,
                      ),
                    ),
                    const Text(
                      'Advanced Room',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    const Text(
                      'My Room',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_myRoom != null)
                      GestureDetector(
                        onTap: () => _enterRoom(_myRoom!),
                        behavior: HitTestBehavior.opaque,
                        child: _RoomRowItem(
                          title: myTitle,
                          tag: myCategory,
                          status: '$myMembers',
                          coverUrl: myCover,
                          placeholderColor: const Color(0xFF0F172A),
                        ),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'No Advance Room purchased yet.',
                          style: TextStyle(fontSize: 13, color: _inkSecondary),
                        ),
                      ),
                    const SizedBox(height: 22),
                    const Text(
                      'The Voice Room I Joined',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!_loading && _joinedRooms.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'No rooms joined yet.',
                          style: TextStyle(fontSize: 13, color: _inkSecondary),
                        ),
                      )
                    else
                      ..._joinedRooms.map((r) {
                        final title = r['title'] as String? ?? 'Voice Room';
                        final tag = r['category'] as String? ?? 'Friends';
                        final members = (r['membersCount'] as num?)?.toInt() ?? 0;
                        final cover = ApiClient.resolveImageUrl(
                          r['coverUrl'] as String?,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: GestureDetector(
                            onTap: () => _enterRoom(r),
                            behavior: HitTestBehavior.opaque,
                            child: _RoomRowItem(
                              title: title,
                              tag: tag,
                              status: '$members',
                              coverUrl: cover,
                              placeholderColor: const Color(0xFFE0E7FF),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomRowItem extends StatelessWidget {
  const _RoomRowItem({
    required this.title,
    required this.tag,
    required this.status,
    required this.placeholderColor,
    this.coverUrl = '',
  });

  final String title;
  final String tag;
  final String status;
  final Color placeholderColor;
  final String coverUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 58,
            height: 58,
            color: placeholderColor,
            child: coverUrl.isNotEmpty
                ? Image.network(coverUrl, fit: BoxFit.cover)
                : const Icon(
                    Icons.mic_rounded,
                    color: Color(0xFF4F46E5),
                    size: 26,
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tag,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    status,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
