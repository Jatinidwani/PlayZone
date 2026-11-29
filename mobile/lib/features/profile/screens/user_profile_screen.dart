import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_charm_badge.dart';
import '../../../core/widgets/pz_luxury_title.dart';
import '../../auth/screens/login_screen.dart';
import '../../games/screens/games_lobby_screen.dart';
import 'edit_profile_screen.dart';
import 'moments_screen.dart';
import 'profile_view_screen.dart';

/// User Profile ("Me") screen matching the dark purple atmospheric UI.
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const _bgDark = Color(0xFF0E0C1A);
  static const _cardBg = Color(0xFF171426);
  static const _cardBorder = Color(0xFF252238);
  static const _textPrimary = Colors.white;
  static const _textMuted = Color(0xFF94A3B8);

  int _totalVisitors = 0;

  @override
  void initState() {
    super.initState();
    ApiClient.userRevision.addListener(_onUserChanged);
    _refreshProfile();
    _loadVisitorCount();
  }

  @override
  void dispose() {
    ApiClient.userRevision.removeListener(_onUserChanged);
    super.dispose();
  }

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshProfile() async {
    await ApiClient.refreshMe();
    if (mounted) setState(() {});
  }

  Future<void> _loadVisitorCount() async {
    if (ApiClient.currentUser == null) return;
    try {
      final data = await ApiClient.fetchMyVisitors();
      if (!mounted) return;
      setState(() {
        _totalVisitors = (data['totalVisitors'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  String get _displayName =>
      ApiClient.currentUser?.displayName ?? 'PlayerOne';
  String get _initials => ApiClient.currentUser?.initials ?? 'PO';
  int get _level => ApiClient.currentUser?.level ?? 1;
  String get _bio {
    final sig = ApiClient.currentUser?.signature ?? '';
    return sig.isEmpty ? 'Play • Connect • Enjoy' : sig;
  }

  Future<void> _openEditProfile() async {
    final result = await Navigator.of(context).push<(String, String)>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          initialName: _displayName,
          initialBio: ApiClient.currentUser?.signature ?? _bio,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {});
    }
  }

  Future<void> _openProfileView() async {
    final user = ApiClient.currentUser;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileViewScreen(
          displayName: _displayName,
          initials: _initials,
          avatarUrl: user?.avatarUrl,
          userId: user?.publicId ?? '62409162',
          level: _level,
          charm: user?.charm ?? 0,
          squadName: user?.squadName ?? 'PLAYZONE',
          signature: _bio,
          titles: user == null
              ? const [
                  UserTitleBadge(
                    label: 'Ludo King',
                    icon: Icons.casino_rounded,
                    color: AppColors.primary,
                  ),
                ]
              : user.titles
                  .map(
                    (t) => UserTitleBadge(
                      label: t['label'] as String? ?? 'Title',
                      icon: Icons.workspace_premium_rounded,
                      color: AppColors.primary,
                    ),
                  )
                  .toList(),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openVisitorsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _VisitorsSheet(),
    );
    _loadVisitorCount();
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ProfileSettingsSheet(),
    );
  }

  void _showComingSoon(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1200),
        content: Text('$title — coming soon!'),
      ),
    );
  }

  void _copyId(String publicId) {
    Clipboard.setData(ClipboardData(text: publicId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1200),
        content: Text('Copied ID: $publicId'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiClient.currentUser;
    final publicId = user?.publicId ?? '62409162';
    final squadName = user?.squadName ?? 'PLAYZONE';
    final charm = user?.charm ?? 0;
    final gender = (user?.gender ?? '').trim().toLowerCase();
    final genderSymbol = gender == 'female' ? '♀' : '♂';

    return Scaffold(
      backgroundColor: _bgDark,
      body: Stack(
        children: [
          // Top atmospheric purple glow
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 240,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF422159),
                    Color(0xFF28153B),
                    _bgDark,
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Top App Bar Row (< Profile + Settings)
                      Row(
                        children: [
                          _CircleActionBtn(
                            icon: Icons.arrow_back_ios_new_rounded,
                            iconSize: 16,
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Profile',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                          const Spacer(),
                          _CircleActionBtn(
                            icon: Icons.settings_outlined,
                            iconSize: 20,
                            onTap: _openSettingsSheet,
                          ),
                        ],
                      ),

                      // Small Camera button on top-right of banner
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 2),
                          child: _CircleActionBtn(
                            size: 34,
                            icon: Icons.camera_alt_outlined,
                            iconSize: 16,
                            onTap: _openEditProfile,
                          ),
                        ),
                      ),

                      // 2. Avatar + Name + Handle / Region
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: _openProfileView,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 86,
                                  height: 86,
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFD8B4FE),
                                      width: 2.5,
                                    ),
                                  ),
                                  child: PZAvatar(
                                    initials: _initials,
                                    avatarUrl: user?.avatarUrl,
                                    size: 78,
                                  ),
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: 0,
                                  child: GestureDetector(
                                    onTap: _openEditProfile,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE9D5FF),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: _bgDark,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_outlined,
                                        size: 14,
                                        color: Color(0xFF3B0764),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: GestureDetector(
                              onTap: _openProfileView,
                              behavior: HitTestBehavior.opaque,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 12),
                                  Text(
                                    _displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  GestureDetector(
                                    onTap: () => _copyId(publicId),
                                    child: Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'ID: $publicId',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: _textMuted,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.copy_rounded,
                                              size: 13,
                                              color: _textMuted,
                                            ),
                                          ],
                                        ),
                                        Text(
                                          '$genderSymbol Lv.$_level',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Color(0xFF60A5FA),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const Text(
                                          '🇮🇳 India',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: _textMuted,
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

                      const SizedBox(height: 14),

                      // 3. Charm Badge + Luxury Title Row
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          PZCharmBadge(charm: charm),
                          LuxuryTitleBanner(
                            title: squadName,
                            gradientColors: const [
                              Color(0xFF064E3B),
                              Color(0xFF059669),
                              Color(0xFF047857),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // 4. 4-Column Quick Actions Card
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _DarkQuickTile(
                              icon: Icons.favorite_border_rounded,
                              iconColor: const Color(0xFFF472B6),
                              circleColor: const Color(0xFF331D34),
                              label: 'CP Life',
                              onTap: () => _showComingSoon('CP Life'),
                            ),
                            _DarkQuickTile(
                              icon: Icons.person_outline_rounded,
                              iconColor: const Color(0xFFA78BFA),
                              circleColor: const Color(0xFF242142),
                              label: 'Avatar',
                              onTap: _openEditProfile,
                            ),
                            _DarkQuickTile(
                              icon: Icons.shopping_bag_outlined,
                              iconColor: const Color(0xFFFBBF24),
                              circleColor: const Color(0xFF34291D),
                              label: 'Shop',
                              onTap: () => _showComingSoon('Shop'),
                            ),
                            _DarkQuickTile(
                              icon: Icons.auto_awesome_outlined,
                              iconColor: const Color(0xFF38BDF8),
                              circleColor: const Color(0xFF182E38),
                              label: 'Creator',
                              hasCrownBadge: true,
                              onTap: () => _showComingSoon('Creator Center'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      // 5. SQUAD Section
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          'SQUAD',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _textMuted,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: _openProfileView,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _cardBg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _cardBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF4F46E5),
                                      Color(0xFF7C3AED),
                                    ],
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  squadName.isNotEmpty
                                      ? squadName[0].toUpperCase()
                                      : 'P',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            squadName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: _textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF6D28D9),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.shield_rounded,
                                                size: 11,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                '$_level',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'PlayZone Club · Member',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: _textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // 6. ACTIVITY Section
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          'ACTIVITY',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _textMuted,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          children: [
                            _DarkActivityTile(
                              icon: Icons.photo_outlined,
                              iconColor: const Color(0xFFA78BFA),
                              iconBg: const Color(0xFF2B234A),
                              title: 'Moments',
                              subtitle: 'Share your PlayZone journey',
                              onTap: () {
                                final u = ApiClient.currentUser;
                                if (u == null) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => MomentsScreen(
                                      targetUserId: u.id,
                                      displayName: _displayName,
                                      isOwnProfile: true,
                                    ),
                                  ),
                                );
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.article_outlined,
                              iconColor: const Color(0xFFFBBF24),
                              iconBg: const Color(0xFF362A1B),
                              title: 'My Pages',
                              subtitle: 'Make your page & post stories',
                              onTap: _openProfileView,
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.emoji_events_outlined,
                              iconColor: const Color(0xFF2DD4BF),
                              iconBg: const Color(0xFF163038),
                              title: 'Stats',
                              subtitle: 'Your achievements & records',
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const GamesLobbyScreen(),
                                  ),
                                );
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.visibility_outlined,
                              iconColor: const Color(0xFFEC4899),
                              iconBg: const Color(0xFF36192C),
                              title: 'Visitors',
                              subtitle: 'See who visited your profile',
                              badgeCount: _totalVisitors > 0
                                  ? '$_totalVisitors'
                                  : null,
                              onTap: _openVisitorsSheet,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      // 7. MORE Section
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          'MORE',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _textMuted,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          children: [
                            _DarkActivityTile(
                              icon: Icons.person_add_alt_1_outlined,
                              iconColor: const Color(0xFFA78BFA),
                              iconBg: const Color(0xFF2B234A),
                              title: 'Invite Friends',
                              subtitle: 'Bring more friends to PlayZone',
                              onTap: () => _showComingSoon('Invite Friends'),
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.shield_outlined,
                              iconColor: const Color(0xFFF59E0B),
                              iconBg: const Color(0xFF362A1B),
                              title: 'Badge',
                              subtitle: 'Show your unique identity',
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _MiniProfileBadgeIcon(
                                    borderColor: const Color(0xFF34D399),
                                    bgColor: const Color(0xFF103227),
                                    icon: Icons.person_outline_rounded,
                                  ),
                                  const SizedBox(width: 4),
                                  _MiniProfileBadgeIcon(
                                    borderColor: const Color(0xFFFBBF24),
                                    bgColor: const Color(0xFF362A1B),
                                    icon: Icons.home_outlined,
                                  ),
                                ],
                              ),
                              onTap: () => _showComingSoon('Badge'),
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.lightbulb_outline_rounded,
                              iconColor: const Color(0xFF2DD4BF),
                              iconBg: const Color(0xFF163038),
                              title: 'Contribution',
                              subtitle: 'Suggestion box & add music',
                              onTap: () => _showComingSoon('Contribution'),
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.help_outline_rounded,
                              iconColor: const Color(0xFFEC4899),
                              iconBg: const Color(0xFF36192C),
                              title: 'Help & Support',
                              subtitle: 'FAQ and chat with the PlayZone team',
                              onTap: () => _showComingSoon('Help & Support'),
                            ),
                            Divider(
                              height: 1,
                              indent: 68,
                              color: _cardBorder.withValues(alpha: 0.9),
                            ),
                            _DarkActivityTile(
                              icon: Icons.cached_rounded,
                              iconColor: const Color(0xFFA78BFA),
                              iconBg: const Color(0xFF2B234A),
                              title: 'Clear cache',
                              subtitle: 'Free up temporary space',
                              onTap: () {
                                PaintingBinding.instance.imageCache.clear();
                                PaintingBinding.instance.imageCache
                                    .clearLiveImages();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Cache cleared!'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleActionBtn extends StatelessWidget {
  const _CircleActionBtn({
    required this.icon,
    required this.onTap,
    this.size = 38,
    this.iconSize = 18,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.10),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: iconSize, color: Colors.white),
      ),
    );
  }
}

class _DarkQuickTile extends StatelessWidget {
  const _DarkQuickTile({
    required this.icon,
    required this.iconColor,
    required this.circleColor,
    required this.label,
    required this.onTap,
    this.hasCrownBadge = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color circleColor;
  final String label;
  final VoidCallback onTap;
  final bool hasCrownBadge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: circleColor,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: iconColor, size: 22),
              ),
              if (hasCrownBadge)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFBBF24),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.workspace_premium_rounded,
                      size: 11,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _DarkActivityTile extends StatelessWidget {
  const _DarkActivityTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeCount,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badgeCount;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              trailing!,
              const SizedBox(width: 8),
            ],
            if (badgeCount != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeCount!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD8B4FE),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniProfileBadgeIcon extends StatelessWidget {
  const _MiniProfileBadgeIcon({
    required this.borderColor,
    required this.bgColor,
    required this.icon,
  });

  final Color borderColor;
  final Color bgColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 13, color: borderColor),
    );
  }
}

class _VisitorsSheet extends StatefulWidget {
  const _VisitorsSheet();

  @override
  State<_VisitorsSheet> createState() => _VisitorsSheetState();
}

class _VisitorsSheetState extends State<_VisitorsSheet> {
  int _totalVisits = 0;
  List<Map<String, dynamic>> _visitors = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.fetchMyVisitors();
      if (!mounted) return;
      final totalCount = (data['totalVisitors'] as num?)?.toInt() ?? 0;
      final newCount = (data['newVisitors'] as num?)?.toInt() ?? 0;
      final list = (data['visitors'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      setState(() {
        _totalVisits = totalCount;
        _visitors = list;
        _loading = false;
      });
      if (newCount > 0) {
        ApiClient.markVisitorsSeen();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _formatVisitMeta(Map<String, dynamic> v) {
    final iso = v['visitedAt'] as String?;
    String timeLabel = 'recently';
    if (iso != null && iso.isNotEmpty) {
      final dt = DateTime.tryParse(iso)?.toLocal();
      if (dt != null) {
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 1) {
          timeLabel = 'just now';
        } else if (diff.inMinutes < 60) {
          timeLabel = '${diff.inMinutes} m ago';
        } else if (diff.inHours < 24) {
          timeLabel = '${diff.inHours} h ago';
        } else if (diff.inDays == 1) {
          timeLabel = 'yesterday';
        } else {
          timeLabel = '${diff.inDays} days ago';
        }
      }
    }
    final visitCount = (v['visitCount'] as num?)?.toInt() ?? 1;
    if (visitCount > 1) {
      return '$timeLabel · $visitCount visits';
    }
    return timeLabel;
  }

  @override
  Widget build(BuildContext context) {
    final uniqueCount = _visitors.length;
    final totalVisits = _totalVisits > 0 ? _totalVisits : uniqueCount;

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
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
              child: Row(
                children: [
                  const Text(
                    'Visitors',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  _VisitorStatPill(
                    value: '$totalVisits',
                    label: 'Total visits',
                  ),
                  const SizedBox(width: 8),
                  _VisitorStatPill(
                    value: '$uniqueCount',
                    label: 'Unique',
                  ),
                  const SizedBox(width: 6),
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
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFFA78BFA),
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFF9E99B0),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : _visitors.isEmpty
                          ? const Center(
                              child: Text(
                                'No profile visitors yet.',
                                style: TextStyle(
                                  color: Color(0xFF9E99B0),
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                4,
                                16,
                                18,
                              ),
                              itemCount: _visitors.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final v = _visitors[index];
                                final name =
                                    v['displayName'] as String? ?? 'Player';
                                final initials = name.length >= 2
                                    ? name.substring(0, 2).toUpperCase()
                                    : 'PL';
                                final avatarUrl = v['avatarUrl'] as String?;

                                return InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ProfileViewScreen(
                                          targetUserId:
                                              v['visitorUserId'] as String?,
                                          displayName: name,
                                          initials: initials,
                                          avatarUrl: avatarUrl,
                                          userId:
                                              v['publicId'] as String? ?? '',
                                          level:
                                              (v['level'] as num?)?.toInt() ??
                                                  1,
                                          charm:
                                              (v['charm'] as num?)?.toInt() ??
                                                  0,
                                          squadName:
                                              v['squadName'] as String? ??
                                                  'PLAYZONE',
                                          signature:
                                              v['signature'] as String? ?? '',
                                          isOwnProfile: false,
                                        ),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E1B2D),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0xFF2B2740),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(1.5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: const Color(0xFF7B68B8),
                                              width: 1.4,
                                            ),
                                          ),
                                          child: PZAvatar(
                                            avatarUrl: avatarUrl,
                                            initials: initials,
                                            size: 42,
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
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatVisitMeta(v),
                                                style: const TextStyle(
                                                  color: Color(0xFF9E99B0),
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: Color(0xFF9E99B0),
                                          size: 20,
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

class _VisitorStatPill extends StatelessWidget {
  const _VisitorStatPill({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF232033),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF9E99B0),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSettingsSheet extends StatefulWidget {
  const _ProfileSettingsSheet();

  @override
  State<_ProfileSettingsSheet> createState() => _ProfileSettingsSheetState();
}

class _ProfileSettingsSheetState extends State<_ProfileSettingsSheet> {
  bool _showPrivacy = false;
  bool _appSounds = true;
  bool _allowNsfw = false;
  late String _onlineMode =
      (ApiClient.currentUser?.showOnlineStatus ?? true) ? 'everyone' : 'none';

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _setOnlineMode(String mode) async {
    setState(() => _onlineMode = mode);
    try {
      await ApiClient.updatePrivacy(
        allowFriendRequests:
            ApiClient.currentUser?.allowFriendRequests ?? true,
        friendsOnlyInvites: ApiClient.currentUser?.friendsOnlyInvites ?? false,
        showOnlineStatus: mode != 'none',
      );
    } catch (_) {}
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Sign out',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Are you sure you want to sign out of PlayZone?',
          style: TextStyle(color: Color(0xFF9E99B0)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF9E99B0)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text(
              'Sign out',
              style: TextStyle(
                color: Color(0xFFF87171),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ApiClient.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF171424),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const SizedBox(height: 12),
              if (!_showPrivacy) ...[
                _SettingsSheetRow(
                  icon: Icons.edit_outlined,
                  label: 'Edit profile',
                  onTap: () {
                    Navigator.of(context).pop();
                    _showMsg('Edit profile is coming soon!');
                  },
                ),
                _SettingsSheetRow(
                  icon: Icons.notifications_none_rounded,
                  label: 'Turn on notifications',
                  onTap: () {
                    Navigator.of(context).pop();
                    _showMsg('Notifications enabled');
                  },
                ),
                _SettingsSheetRow(
                  icon: Icons.lock_outline_rounded,
                  label: 'Privacy',
                  onTap: () => setState(() => _showPrivacy = true),
                ),
                _SettingsSheetRow(
                  icon: Icons.volume_up_outlined,
                  label: 'Fix mic & sound issues',
                  onTap: () {
                    Navigator.of(context).pop();
                    _showMsg('Audio & mic settings refreshed');
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.volume_up_outlined,
                        color: Colors.white,
                        size: 21,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'App sounds',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Rewards and popups play a short sound',
                              style: TextStyle(
                                color: Color(0xFF9E99B0),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _appSounds,
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF8B63F6),
                        inactiveThumbColor: Colors.white,
                        inactiveTrackColor: const Color(0xFF3A364F),
                        onChanged: (v) => setState(() => _appSounds = v),
                      ),
                    ],
                  ),
                ),
                _SettingsSheetRow(
                  icon: Icons.help_outline_rounded,
                  label: 'Help & Support',
                  onTap: () {
                    Navigator.of(context).pop();
                    _showMsg('Help & Support is coming soon!');
                  },
                ),
                _SettingsSheetRow(
                  icon: Icons.logout_rounded,
                  label: 'Sign out',
                  color: const Color(0xFFF87171),
                  onTap: _signOut,
                ),
              ] else ...[
                // Online Status (Privacy) Sheet View
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _showPrivacy = false),
                      child: const Padding(
                        padding: EdgeInsets.only(right: 12, top: 4, bottom: 4),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const Text(
                      'Online Status',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFF9E99B0),
                        size: 22,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  "Who sees that you're online, and the room you're in.",
                  style: TextStyle(
                    color: Color(0xFF9E99B0),
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 14),
                _OnlineRadioOption(
                  label: 'Show online status with everyone',
                  selected: _onlineMode == 'everyone',
                  onTap: () => _setOnlineMode('everyone'),
                ),
                _OnlineRadioOption(
                  label: 'Show online status with friends',
                  selected: _onlineMode == 'friends',
                  onTap: () => _setOnlineMode('friends'),
                ),
                _OnlineRadioOption(
                  label: 'Do not show online status',
                  selected: _onlineMode == 'none',
                  onTap: () => _setOnlineMode('none'),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Content',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Allow NSFW content (18+)',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Off: 18+ rooms stay hidden and abusive words in gift notes show as ***',
                            style: TextStyle(
                              color: Color(0xFF9E99B0),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Switch(
                      value: _allowNsfw,
                      activeThumbColor: Colors.white,
                      activeTrackColor: const Color(0xFF8B63F6),
                      inactiveThumbColor: Colors.white,
                      inactiveTrackColor: const Color(0xFF3A364F),
                      onChanged: (v) => setState(() => _allowNsfw = v),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSheetRow extends StatelessWidget {
  const _SettingsSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineRadioOption extends StatelessWidget {
  const _OnlineRadioOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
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
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xFF8B63F6)
                      : const Color(0xFF4B4760),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF8B63F6),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
