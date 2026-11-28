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
  String _friendshipStatus = 'none';
  bool _sendingRequest = false;
  late bool _loadingProfile = !widget.isOwnProfile;
  int _momentsCount = 0;
  int _visitorCount = 0;
  StreamSubscription<Map<String, dynamic>>? _giftSub;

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
      final newCharm =
          (event['receiverCharm'] as num?)?.toInt() ?? (_charm + gained);
      final newLevel = (event['receiverLevel'] as num?)?.toInt();
      setState(() {
        _charm = newCharm;
        if (newLevel != null) _level = newLevel;
      });
    });
  }

  @override
  void dispose() {
    _giftSub?.cancel();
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
          _name = user['displayName'] as String? ?? _name;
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
    final targetId = _targetUuid;
    if (targetId == null || targetId.isEmpty || _sendingRequest) return;
    setState(() => _sendingRequest = true);
    try {
      await ApiClient.sendFriendRequest(targetId);
      if (!mounted) return;
      setState(() => _friendshipStatus = 'pending_sent');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend request sent to $_name!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sendingRequest = false);
    }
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
    Clipboard.setData(ClipboardData(text: widget.userId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('ID ${widget.userId} copied!')),
    );
  }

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
