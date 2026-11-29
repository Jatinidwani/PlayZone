import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_charm_badge.dart';
import '../../../core/widgets/pz_luxury_title.dart';
import '../../social/screens/friends_screen.dart';
import '../../social/screens/private_chat_screen.dart';
import 'edit_profile_screen.dart';
import 'moments_screen.dart';
import 'profile_social_demo_screens.dart';
import 'visitors_screen.dart';

/// Represents an earned, event, or purchased user title badge.
class UserTitleBadge {
  const UserTitleBadge({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;
}

/// Full profile view screen (for own profile or viewing another player).
/// Uses PlayZone's white-fade theme with horizontal header, Moments, Gift card, and Signature.
class ProfileViewScreen extends StatefulWidget {
  const ProfileViewScreen({
    super.key,
    this.targetUserId,
    this.displayName = 'PlayerOne',
    this.initials = 'PO',
    this.avatarUrl,
    this.userId = '62409162',
    this.level = 4,
    this.charm = 0,
    this.gamesPlayed = 0,
    this.squadName = 'PLAYZONE',
    this.signature = 'This user has not set a signature yet.',
    this.titles = const [],
    this.isOwnProfile = true,
  });

  final String? targetUserId;
  final String displayName;
  final String initials;
  final String? avatarUrl;
  final String userId;
  final int level;
  final int charm;
  final int gamesPlayed;
  final String squadName;
  final String signature;
  final List<UserTitleBadge> titles;
  final bool isOwnProfile;

  @override
  State<ProfileViewScreen> createState() => _ProfileViewScreenState();
}

class _ProfileViewScreenState extends State<ProfileViewScreen> {
  late String _name = widget.displayName;
  late String _signature =
      widget.isOwnProfile ? widget.signature : '';
  late String? _avatarUrl = widget.avatarUrl;
  late int _level = widget.level;
  late int _charm = widget.isOwnProfile ? widget.charm : 0;
  late int _gamesPlayed = widget.isOwnProfile ? widget.gamesPlayed : 0;
  late String _squadName = widget.squadName;
  late String? _targetUuid = widget.targetUserId;
  late String _publicId = widget.userId;
  String _gender = '';
  String _birthday = '';
  bool _isOnline = false;
  int _giftsReceived = 0;
  int _giftsGiven = 0;
  String _friendshipStatus = 'none';
  bool _sendingRequest = false;
  late bool _loadingProfile = !widget.isOwnProfile;
  int _momentsCount = 0;
  int _visitorCount = 0;
  StreamSubscription<Map<String, dynamic>>? _giftSub;
  StreamSubscription<Map<String, dynamic>>? _statusSub;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  @override
  void initState() {
    super.initState();
    if (!widget.isOwnProfile) {
      _loadRemoteProfile();
      final visitTarget = widget.targetUserId ?? widget.userId;
      if (visitTarget.isNotEmpty && ApiClient.currentUser != null) {
        ApiClient.recordProfileVisit(visitTarget);
      }
    } else {
      _loadOwnFreshProfile();
      _loadVisitorCount();
    }
    _loadMomentsCount();
    _giftSub = SocketService.onGiftReceived.listen((event) {
      final targetId = widget.isOwnProfile
          ? ApiClient.currentUser?.id
          : (_targetUuid ?? widget.targetUserId);
      if (targetId == null || event['receiverId'] != targetId) return;
      if (!mounted) return;
      final gained = (event['charmGained'] as num?)?.toInt() ?? 0;
      final qty = (event['quantity'] as num?)?.toInt() ?? 1;
      final newCharm =
          (event['receiverCharm'] as num?)?.toInt() ?? (_charm + gained);
      final newLevel = (event['receiverLevel'] as num?)?.toInt();
      setState(() {
        _charm = newCharm;
        _giftsReceived += qty;
        if (newLevel != null) _level = newLevel;
      });
    });
    _statusSub = SocketService.onUserStatus.listen((event) {
      final targetId = _targetUuid ?? widget.targetUserId;
      if (targetId == null || event['userId'] != targetId) return;
      if (!mounted) return;
      setState(() {
        _isOnline = event['isOnline'] == true;
      });
    });
  }

  @override
  void dispose() {
    _giftSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }

  Future<void> _loadOwnFreshProfile() async {
    await ApiClient.refreshMe();
    final me = ApiClient.currentUser;
    if (!mounted || me == null) return;
    setState(() {
      _name = me.displayName;
      _avatarUrl = me.avatarUrl;
      _level = me.level;
      _charm = me.charm;
      _squadName = me.squadName;
      if (me.signature.trim().isNotEmpty) {
        _signature = me.signature;
      }
    });
  }

  Future<void> _loadVisitorCount() async {
    if (ApiClient.currentUser == null) return;
    try {
      final data = await ApiClient.fetchMyVisitors();
      if (!mounted) return;
      setState(() {
        _visitorCount = (data['totalVisitors'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  Future<void> _loadMomentsCount() async {
    final targetId = widget.isOwnProfile
        ? (ApiClient.currentUser?.id ?? widget.userId)
        : (widget.targetUserId ?? widget.userId);
    if (targetId.isEmpty || ApiClient.currentUser == null) return;
    try {
      final list = await ApiClient.fetchUserMoments(targetId);
      if (!mounted) return;
      setState(() => _momentsCount = list.length);
    } catch (_) {}
  }

  Future<void> _loadRemoteProfile() async {
    final lookup = widget.targetUserId ?? widget.userId;
    if (lookup.isEmpty || ApiClient.currentUser == null) {
      if (mounted) setState(() => _loadingProfile = false);
      return;
    }
    try {
      final data = await ApiClient.getUserProfile(lookup);
      final user = data['user'] as Map<String, dynamic>?;
      if (!mounted) return;
      if (user != null) {
        setState(() {
          _targetUuid = user['id']?.toString() ?? _targetUuid;
          final pid = user['publicId'] as String?;
          if (pid != null && pid.isNotEmpty) _publicId = pid;
          _name = user['displayName'] as String? ?? _name;
          _gender = user['gender'] as String? ?? '';
          _birthday = user['birthday'] as String? ?? '';
          _isOnline = data['isOnline'] == true;
          _giftsReceived = (data['giftsReceived'] as num?)?.toInt() ?? 0;
          _giftsGiven = (data['giftsGiven'] as num?)?.toInt() ?? 0;
          final sig = (user['signature'] as String? ?? '').trim();
          _signature =
              sig.isEmpty ? 'This user has not set a signature yet.' : sig;
          final av = user['avatarUrl'] as String?;
          if (av != null && av.isNotEmpty) _avatarUrl = av;
          _level = (user['level'] as num?)?.toInt() ?? _level;
          _charm = (user['charm'] as num?)?.toInt() ?? _charm;
          _gamesPlayed = (data['gamesPlayed'] as num?)?.toInt() ?? 0;
          _squadName = user['squadName'] as String? ?? _squadName;
          _friendshipStatus = data['friendshipStatus'] as String? ?? 'none';
          _loadingProfile = false;
        });
      } else {
        setState(() => _loadingProfile = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _sendFriendRequest() async {
    final targetId = _targetUuid ?? widget.targetUserId ?? _publicId;
    if (targetId.isEmpty || _sendingRequest) return;
    final previous = _friendshipStatus;
    setState(() {
      _sendingRequest = true;
      _friendshipStatus = 'pending_sent';
    });
    try {
      await ApiClient.sendFriendRequest(targetId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend request sent to $_name!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _friendshipStatus = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sendingRequest = false);
    }
  }

  void _openRemoteChat() {
    final targetId = _targetUuid ?? widget.targetUserId ?? _publicId;
    if (targetId.isEmpty) return;
    final initials = _name.length >= 2
        ? _name.substring(0, 2).toUpperCase()
        : widget.initials;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrivateChatScreen(
          friendId: targetId,
          friendName: _name,
          friendInitials: initials,
          friendAvatarUrl: _avatarUrl,
          isOnline: _isOnline,
        ),
      ),
    );
  }

  Future<void> _openRemoteGiftWall() async {
    final targetId = _targetUuid ?? widget.targetUserId;
    if (targetId == null || targetId.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RemoteGiftWallSheet(
        receiverId: targetId,
        receiverName: _name,
        onGiftSent: (qty, newCharm) {
          if (!mounted) return;
          setState(() {
            _giftsReceived += qty;
            if (newCharm != null) _charm = newCharm;
          });
        },
      ),
    );
  }

  int? _computeAge(String rawBirthday) {
    final cleaned = rawBirthday.trim();
    if (cleaned.isEmpty) return null;
    final asInt = int.tryParse(cleaned);
    if (asInt != null && asInt >= 13 && asInt <= 110) return asInt;
    final dt = DateTime.tryParse(cleaned);
    if (dt == null) return null;
    final now = DateTime.now();
    int age = now.year - dt.year;
    if (now.month < dt.month || (now.month == dt.month && now.day < dt.day)) {
      age--;
    }
    return age > 0 ? age : null;
  }

  Future<void> _openEdit() async {
    final result = await Navigator.of(context).push<(String, String)>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          initialName: _name,
          initialBio: _signature,
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _name = result.$1;
        _signature = result.$2.isEmpty
            ? 'This user has not set a signature yet.'
            : result.$2;
        final av = ApiClient.currentUser?.avatarUrl;
        if (av != null && av.isNotEmpty) {
          _avatarUrl = av;
        }
      });
    }
  }

  void _copyId() {
    Clipboard.setData(ClipboardData(text: _publicId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('ID $_publicId copied!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOwnProfile) {
      return _buildRemoteDarkProfile(context);
    }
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
              // Top Navigation Bar (Back on left, only Settings on right for own profile)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    _CircleTopButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Spacer(),
                    if (widget.isOwnProfile)
                      _CircleTopButton(
                        icon: Icons.settings_outlined,
                        onTap: _openEdit,
                      ),
                  ],
                ),
              ),

              // Scrollable Body
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Horizontal Profile Header: Avatar Left + Info Right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  border: Border.all(
                                    color: _cardBorder,
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black
                                          .withValues(alpha: 0.06),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: PZAvatar(
                                  initials: widget.initials,
                                  avatarUrl: _avatarUrl ??
                                      (widget.userId ==
                                              ApiClient.currentUser?.publicId
                                          ? ApiClient.currentUser?.avatarUrl
                                          : null),
                                  size: 88,
                                  isOnline: false,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Name (no tick)
                                    Text(
                                      _name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: _inkPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // Level, Charm, Squad Pills
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        _LightMetaPill(
                                          label: 'Lv.$_level',
                                          color: _accentIndigo,
                                        ),
                                        PZCharmBadge(charm: _charm),
                                        _LightMetaPill(
                                          icon: Icons.shield_outlined,
                                          label: _squadName,
                                          color: const Color(0xFF475569),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    // Copyable ID
                                    GestureDetector(
                                      onTap: _copyId,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'ID: ${widget.userId}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: _inkSecondary,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(
                                            Icons.copy_rounded,
                                            size: 14,
                                            color: _inkSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // Luxury Title Banner (right above Moments)
                          const Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              LuxuryTitleBanner(title: 'VIP Legend'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Divider(
                            height: 1,
                            color: _cardBorder.withValues(alpha: 0.8),
                          ),

                          // Moments Row
                          InkWell(
                            onTap: () async {
                              final targetId = widget.isOwnProfile
                                  ? (ApiClient.currentUser?.id ?? widget.userId)
                                  : (_targetUuid ?? widget.targetUserId ?? widget.userId);
                              final updatedCount = await Navigator.of(context).push<int>(
                                MaterialPageRoute(
                                  builder: (_) => MomentsScreen(
                                    targetUserId: targetId,
                                    displayName: _name,
                                    isOwnProfile: widget.isOwnProfile,
                                  ),
                                ),
                              );
                              if (updatedCount != null && mounted) {
                                setState(() => _momentsCount = updatedCount);
                              } else {
                                _loadMomentsCount();
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: _inkPrimary,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Moments',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$_momentsCount',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: _inkSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Gift Section (plain text heading, no > arrow)
                          const Text(
                            'Gift',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _cardBorder),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEEF2FF),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: _accentIndigo
                                              .withValues(alpha: 0.2),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.card_giftcard_rounded,
                                        color: _accentIndigo,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 44,
                                  color: _cardBorder,
                                ),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$_gamesPlayed',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: _inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Gift',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 44,
                                  color: _cardBorder,
                                ),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$_charm',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: _inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Star',
                                        style: TextStyle(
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
                          const SizedBox(height: 22),

                          // Signature Section
                          const Text(
                            'Signature',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _signature,
                            style: const TextStyle(
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                              color: _inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // BFF ❤️ 3 Section + 3 Demo Cards (tap anywhere -> MyBffScreen)
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MyBffScreen(),
                                ),
                              );
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Column(
                              children: [
                                const Row(
                                  children: [
                                    Text(
                                      'BFF',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: _inkPrimary,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(
                                      Icons.favorite_rounded,
                                      size: 16,
                                      color: Color(0xFFF43F5E),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '3',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFF43F5E),
                                      ),
                                    ),
                                    Spacer(),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: _inkSecondary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Row(
                                  children: [
                                    Expanded(
                                      child: BffDemoCard(
                                        levelLabel: 'LV3',
                                        badgeIcon: Icons.extension_rounded,
                                        icon: Icons.auto_awesome_rounded,
                                        colors: [
                                          Color(0xFF9381FF),
                                          Color(0xFF6C63FF),
                                        ],
                                        initials: 'HA',
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: BffDemoCard(
                                        levelLabel: 'LV2',
                                        badgeIcon: Icons.extension_rounded,
                                        icon: Icons.weekend_rounded,
                                        colors: [
                                          Color(0xFFA78BFA),
                                          Color(0xFF7C3AED),
                                        ],
                                        initials: 'HR',
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: BffDemoCard(
                                        levelLabel: 'LV1',
                                        badgeIcon: Icons.favorite_rounded,
                                        icon: Icons.send_rounded,
                                        colors: [
                                          Color(0xFF7DD3FC),
                                          Color(0xFF3B82F6),
                                        ],
                                        initials: 'DV',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Guard Row
                          InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => GuardRankingScreen(
                                    displayName: _name,
                                    initials: widget.initials,
                                    avatarUrl: _avatarUrl,
                                  ),
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Text(
                                    'Guard',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  Spacer(),
                                  _MiniCircleThumb(initials: 'HA'),
                                  SizedBox(width: 6),
                                  _MiniCircleThumb(initials: 'HR'),
                                  SizedBox(width: 6),
                                  _MiniCircleThumb(initials: 'TX'),
                                  SizedBox(width: 6),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Advanced Room Row
                          InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => UserAdvancedRoomsScreen(
                                    userId: widget.isOwnProfile
                                        ? (ApiClient.currentUser?.id ?? 'me')
                                        : (_targetUuid ?? widget.userId),
                                  ),
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Text(
                                    'Advanced Room',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  Spacer(),
                                  _MiniRoomThumb(
                                    label: 'N',
                                    bg: Color(0xFF0F172A),
                                  ),
                                  SizedBox(width: 6),
                                  _MiniRoomThumb(
                                    label: 'AF',
                                    bg: Color(0xFF4F46E5),
                                  ),
                                  SizedBox(width: 6),
                                  _MiniRoomThumb(
                                    label: '+54',
                                    bg: Color(0xFF334155),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Family Row (Coming soon)
                          InkWell(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Family coming soon!'),
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Family',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: _inkPrimary,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Coming soon',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Spacer(),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Stats / Visitors Row
                          InkWell(
                            onTap: () async {
                              if (!widget.isOwnProfile) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Only the profile owner can view visitor details'),
                                  ),
                                );
                                return;
                              }
                              final updated = await Navigator.of(context).push<int>(
                                MaterialPageRoute(
                                  builder: (_) => const VisitorsScreen(),
                                ),
                              );
                              if (updated != null && mounted) {
                                setState(() => _visitorCount = updated);
                              } else {
                                _loadVisitorCount();
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Stats',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: _inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.isOwnProfile
                                            ? '$_visitorCount Visitors'
                                            : 'Profile Stats',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSecondary,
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
              ),

              // Bottom Action Buttons
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Row(
                    children: widget.isOwnProfile
                        ? [
                            Expanded(
                              child: _BottomPillButton(
                                icon: Icons.card_giftcard_rounded,
                                label: 'Send Gift',
                                filled: false,
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Open a voice room or friend chat to send gifts!',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _BottomPillButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat',
                                filled: true,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const FriendsScreen(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ]
                        : [
                            Expanded(
                              child: _BottomPillButton(
                                icon: _friendshipStatus == 'accepted'
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.person_add_alt_1_rounded,
                                label: _friendshipStatus == 'accepted'
                                    ? 'Friends'
                                    : _friendshipStatus == 'pending_sent'
                                        ? 'Request Sent'
                                        : 'Add Friend',
                                filled: false,
                                isLoading: _sendingRequest,
                                onTap: _friendshipStatus == 'none'
                                    ? _sendFriendRequest
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _BottomPillButton(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Chat',
                                filled: true,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PrivateChatScreen(
                                        friendId: _targetUuid,
                                        friendName: _name,
                                        friendInitials: widget.initials,
                                        isOnline: true,
                                      ),
                                    ),
                                  );
                                },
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
    );
  }
}

class _CircleTopButton extends StatelessWidget {
  const _CircleTopButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: 20, color: const Color(0xFF0F172A)),
      ),
    );
  }
}

class _LightMetaPill extends StatelessWidget {
  const _LightMetaPill({
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomPillButton extends StatelessWidget {
  const _BottomPillButton({
    required this.icon,
    required this.label,
    required this.filled,
    this.isLoading = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: filled ? const Color(0xFFE2E8F0) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF0F172A),
                ),
              )
            else ...[
              Icon(icon, size: 18, color: const Color(0xFF0F172A)),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniCircleThumb extends StatelessWidget {
  const _MiniCircleThumb({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFEEF2FF),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Center(
        child: Text(
          initials,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(0xFF4F46E5),
          ),
        ),
      ),
    );
  }
}

class _MiniRoomThumb extends StatelessWidget {
  const _MiniRoomThumb({required this.label, required this.bg});

  final String label;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

extension _RemoteDarkProfileExt on _ProfileViewScreenState {
  Widget _buildRemoteDarkProfile(BuildContext context) {
    final initials = _name.length >= 2
        ? _name.substring(0, 2).toUpperCase()
        : widget.initials;
    final age = _computeAge(_birthday);
    final genderLower = _gender.trim().toLowerCase();
    final isFemale = genderLower == 'female' || genderLower == 'f';
    final isMale = genderLower == 'male' || genderLower == 'm';

    return Scaffold(
      backgroundColor: const Color(0xFF0E0C1A),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Atmospheric Purple Banner + Overlapping Avatar
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            height: 185,
                            width: double.infinity,
                            decoration: const BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(-0.25, -0.3),
                                radius: 1.15,
                                colors: [
                                  Color(0xFF4C336D),
                                  Color(0xFF281C3E),
                                  Color(0xFF141022),
                                ],
                              ),
                            ),
                            child: SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  0,
                                ),
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: Row(
                                    children: [
                                      _RemoteCircleBtn(
                                        icon: Icons.chevron_left_rounded,
                                        onTap: () =>
                                            Navigator.of(context).pop(),
                                      ),
                                      const Spacer(),
                                      _RemoteCircleBtn(
                                        icon: Icons.more_vert_rounded,
                                        onTap: () =>
                                            _showRemoteOptionsSheet(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Curved Dark Sheet Seam
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              height: 34,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0E0C1A),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                            ),
                          ),
                          // Overlapping Avatar + Name + Gender/Age/Status
                          Positioned(
                            left: 18,
                            right: 18,
                            bottom: -14,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xFF0E0C1A),
                                  ),
                                  child: PZAvatar(
                                    avatarUrl: _avatarUrl,
                                    initials: initials,
                                    size: 86,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Row(
                                          children: [
                                            if (isMale ||
                                                isFemale ||
                                                age != null) ...[
                                              Icon(
                                                isFemale
                                                    ? Icons.female_rounded
                                                    : Icons.male_rounded,
                                                size: 15,
                                                color: isFemale
                                                    ? const Color(0xFFF472B6)
                                                    : const Color(0xFF60A5FA),
                                              ),
                                              if (age != null) ...[
                                                const SizedBox(width: 2),
                                                Text(
                                                  '$age',
                                                  style: const TextStyle(
                                                    color: Color(0xFF9E99B0),
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(width: 10),
                                            ],
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: _isOnline
                                                    ? const Color(0xFF22C55E)
                                                    : const Color(0xFF64748B),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _isOnline ? 'Online' : 'Offline',
                                              style: TextStyle(
                                                color: _isOnline
                                                    ? const Color(0xFF86EFAC)
                                                    : const Color(0xFF9E99B0),
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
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

                      const SizedBox(height: 26),

                      // ID Row
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: GestureDetector(
                          onTap: _copyId,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'ID: $_publicId',
                                style: const TextStyle(
                                  color: Color(0xFF9E99B0),
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 7),
                              const Icon(
                                Icons.copy_rounded,
                                color: Color(0xFF9E99B0),
                                size: 15,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Stats Card: GIFTS | GIVEN (Friends & Charm ignored per spec)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          decoration: BoxDecoration(
                            color: const Color(0xFF171424),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF262238),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '$_giftsReceived',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'GIFTS',
                                      style: TextStyle(
                                        color: Color(0xFF9E99B0),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 32,
                                color: const Color(0xFF262238),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '$_giftsGiven',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'GIVEN',
                                      style: TextStyle(
                                        color: Color(0xFF9E99B0),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                  ],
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

              // Bottom Pinned Action Bar: [Add friend / Requested / Send Gift] | [Message]
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Row(
                    children: [
                      Expanded(child: _buildRemoteLeftActionBtn()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: _openRemoteChat,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: const LinearGradient(
                                colors: [Color(0xFFD96CE8), Color(0xFF8B63F6)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Message',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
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
            ],
          ),
        ),
      ),
    );
  }

  void _showRemoteOptionsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF171424),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4B4760),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        _publicId.isNotEmpty ? _publicId : _name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFF9E99B0),
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _RemoteOptionRow(
                    icon: Icons.shield_outlined,
                    iconColor: Colors.white,
                    iconBg: const Color(0xFF211E30),
                    label: 'Delete guard',
                    labelColor: Colors.white,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Delete guard is coming soon!'),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, color: Color(0xFF252136)),
                  _RemoteOptionRow(
                    icon: Icons.lock_outline_rounded,
                    iconColor: const Color(0xFFF87171),
                    iconBg: const Color(0xFF2C1924),
                    label: 'Block',
                    labelColor: const Color(0xFFF87171),
                    onTap: () async {
                      Navigator.of(sheetCtx).pop();
                      final targetId = _targetUuid ?? widget.targetUserId;
                      if (targetId == null || targetId.isEmpty) return;
                      try {
                        await ApiClient.blockUser(targetId);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Blocked $_name')),
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              e.toString().replaceFirst('Exception: ', ''),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(height: 1, color: Color(0xFF252136)),
                  _RemoteOptionRow(
                    icon: Icons.outlined_flag_rounded,
                    iconColor: const Color(0xFFF87171),
                    iconBg: const Color(0xFF2C1924),
                    label: 'Report user',
                    labelColor: const Color(0xFFF87171),
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Report user is coming soon!'),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => Navigator.of(sheetCtx).pop(),
                    child: Container(
                      width: double.infinity,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1C2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2D2942)),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRemoteLeftActionBtn() {
    if (_friendshipStatus == 'accepted') {
      return GestureDetector(
        onTap: _openRemoteGiftWall,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF1F1B33),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF6B4EDB)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.card_giftcard_rounded,
                color: Color(0xFFE07BF3),
                size: 19,
              ),
              SizedBox(width: 8),
              Text(
                'Send Gift',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_friendshipStatus == 'pending_sent') {
      return Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1728),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2B2740)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_rounded,
              color: Color(0xFF9E99B0),
              size: 18,
            ),
            SizedBox(width: 7),
            Text(
              'Requested',
              style: TextStyle(
                color: Color(0xFF9E99B0),
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: _sendingRequest ? null : _sendFriendRequest,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF1C182B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2D2942)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_add_alt_1_outlined,
              color: Colors.white,
              size: 19,
            ),
            SizedBox(width: 8),
            Text(
              'Add friend',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoteCircleBtn extends StatelessWidget {
  const _RemoteCircleBtn({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.12),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _RemoteOptionRow extends StatelessWidget {
  const _RemoteOptionRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    required this.labelColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  final Color labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 19),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoteGiftWallSheet extends StatefulWidget {
  const _RemoteGiftWallSheet({
    required this.receiverId,
    required this.receiverName,
    required this.onGiftSent,
  });

  final String receiverId;
  final String receiverName;
  final void Function(int qty, int? newCharm) onGiftSent;

  @override
  State<_RemoteGiftWallSheet> createState() => _RemoteGiftWallSheetState();
}

class _RemoteGiftWallSheetState extends State<_RemoteGiftWallSheet> {
  List<Map<String, dynamic>> _gifts = [];
  bool _loading = true;
  String? _sendingGiftId;

  @override
  void initState() {
    super.initState();
    _loadGifts();
  }

  Future<void> _loadGifts() async {
    try {
      final list = await ApiClient.getGifts();
      if (!mounted) return;
      setState(() {
        _gifts = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send(Map<String, dynamic> gift) async {
    final giftId = gift['id'] as String? ?? '';
    if (giftId.isEmpty || _sendingGiftId != null) return;
    setState(() => _sendingGiftId = giftId);
    try {
      final res = await ApiClient.sendGift(
        receiverId: widget.receiverId,
        giftId: giftId,
        quantity: 1,
      );
      if (!mounted) return;
      final newCharm = (res['receiverCharm'] as num?)?.toInt();
      widget.onGiftSent(1, newCharm);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sent ${gift['name'] ?? 'Gift'} to ${widget.receiverName}!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sendingGiftId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myCoins = ApiClient.currentUser?.coins ?? 0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.56,
      decoration: const BoxDecoration(
        color: Color(0xFF171424),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF4B4760),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
              child: Row(
                children: [
                  Text(
                    'Send Gift to ${widget.receiverName}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF232033),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.monetization_on_rounded,
                          color: Color(0xFFFBBF24),
                          size: 15,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$myCoins',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF9E99B0),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFF262238)),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFA78BFA),
                      ),
                    )
                  : _gifts.isEmpty
                      ? const Center(
                          child: Text(
                            'No gifts available right now.',
                            style: TextStyle(color: Color(0xFF9E99B0)),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.86,
                          ),
                          itemCount: _gifts.length,
                          itemBuilder: (context, index) {
                            final g = _gifts[index];
                            final id = g['id'] as String? ?? '';
                            final name = g['name'] as String? ?? 'Gift';
                            final cost =
                                (g['coinCost'] as num?)?.toInt() ?? 0;
                            final isBusy = _sendingGiftId == id;

                            return GestureDetector(
                              onTap: () => _send(g),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1F1B2E),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFF2D2842),
                                  ),
                                ),
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (isBusy)
                                      const SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFFE07BF3),
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.card_giftcard_rounded,
                                        color: Color(0xFFE07BF3),
                                        size: 32,
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.monetization_on_rounded,
                                          color: Color(0xFFFBBF24),
                                          size: 13,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '$cost',
                                          style: const TextStyle(
                                            color: Color(0xFFFBBF24),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
