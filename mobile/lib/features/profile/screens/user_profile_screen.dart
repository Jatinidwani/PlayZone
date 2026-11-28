import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../games/screens/games_lobby_screen.dart';
import 'edit_profile_screen.dart';
import 'moments_screen.dart';
import 'profile_view_screen.dart';
import 'settings_screen.dart';
import 'visitors_screen.dart';

/// User Profile ("Me") screen with level progress, quick actions, and menu cards.
class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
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
  int get _level => ApiClient.currentUser?.level ?? 4;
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

  void _showComingSoon(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1200),
        content: Text('$title — coming in upcoming phases!'),
      ),
    );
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Top Settings Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          onPressed: _openEditProfile,
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Color(0xFF334155),
                          ),
                          tooltip: 'Edit Profile',
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: Color(0xFF334155),
                          ),
                          tooltip: 'Settings',
                        ),
                      ],
                    ),

                    // 2. Profile Identity Header (tap to open ProfileViewScreen)
                    GestureDetector(
                      onTap: _openProfileView,
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: _accentIndigo,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _accentIndigo.withValues(
                                        alpha: 0.16,
                                      ),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: ApiClient.resolveImageUrl(
                                            ApiClient.currentUser?.avatarUrl,
                                          ).isNotEmpty
                                      ? Image.network(
                                          ApiClient.resolveImageUrl(
                                            ApiClient.currentUser?.avatarUrl,
                                          ),
                                          width: 76,
                                          height: 76,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Text(
                                              _initials,
                                              style: const TextStyle(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w800,
                                                color: _accentIndigo,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            _initials,
                                            style: const TextStyle(
                                              fontSize: 26,
                                              fontWeight: FontWeight.w800,
                                              color: _accentIndigo,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: AppColors.success,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: _inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Text(
                                      'Lv.$_level',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _inkPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: const LinearProgressIndicator(
                                          value: 0.72,
                                          minHeight: 6,
                                          backgroundColor: Color(0xFFE2E8F0),
                                          color: _accentIndigo,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      '546 / 680',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _inkSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _bio,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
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

                    // 3. Clean Quick Actions (VIP, Shop, Games — no boxes, no >)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ProfileQuickTile(
                          icon: Icons.diamond_rounded,
                          color: const Color(0xFFD97706),
                          iconBg: const Color(0xFFFEF3C7),
                          label: 'VIP',
                          onTap: () => _showComingSoon('VIP'),
                        ),
                        _ProfileQuickTile(
                          icon: Icons.storefront_rounded,
                          color: const Color(0xFFDC2626),
                          iconBg: const Color(0xFFFEE2E2),
                          label: 'Shop',
                          onTap: () => _showComingSoon('Avatar Shop'),
                        ),
                        _ProfileQuickTile(
                          icon: Icons.sports_esports_rounded,
                          color: _accentIndigo,
                          iconBg: const Color(0xFFEDE9FE),
                          label: 'Games',
                          badgeText: 'New',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const GamesLobbyScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Divider(
                      height: 1,
                      color: _cardBorder.withValues(alpha: 0.8),
                    ),

                    // 4. Flat Profile Menu List (no card containers)
                    _ProfileMenuTile(
                      icon: Icons.movie_creation_outlined,
                      iconBg: _accentIndigo,
                      title: 'Moments',
                      subtitle: 'Your highlights & memories',
                      onTap: () {
                        final user = ApiClient.currentUser;
                        if (user == null) return;
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MomentsScreen(
                              targetUserId: user.id,
                              displayName: _displayName,
                              isOwnProfile: true,
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(
                      height: 1,
                      color: _cardBorder.withValues(alpha: 0.7),
                    ),
                    _ProfileMenuTile(
                      icon: Icons.bar_chart_rounded,
                      iconBg: const Color(0xFF2563EB),
                      title: 'Stats',
                      subtitle: 'Track your Ludo & Jackaroo wins',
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
                      color: _cardBorder.withValues(alpha: 0.7),
                    ),
                    _ProfileMenuTile(
                      icon: Icons.visibility_outlined,
                      iconBg: _accentIndigo,
                      title: 'Visitors',
                      subtitle: 'See who visited your profile',
                      badgeCount: '$_totalVisitors',
                      onTap: () async {
                        final updated = await Navigator.of(context).push<int>(
                          MaterialPageRoute(
                            builder: (_) => const VisitorsScreen(),
                          ),
                        );
                        if (updated != null && mounted) {
                          setState(() => _totalVisitors = updated);
                        } else {
                          _loadVisitorCount();
                        }
                      },
                    ),
                    Divider(
                      height: 1,
                      color: _cardBorder.withValues(alpha: 0.7),
                    ),
                    _ProfileMenuTile(
                      icon: Icons.person_add_alt_1_rounded,
                      iconBg: const Color(0xFF059669),
                      title: 'Invite Friends',
                      subtitle: 'Bring your friends to PlayZone',
                      onTap: () => _showComingSoon('Invite Friends'),
                    ),
                    Divider(
                      height: 1,
                      color: _cardBorder.withValues(alpha: 0.7),
                    ),
                    _ProfileMenuTile(
                      icon: Icons.workspace_premium_rounded,
                      iconBg: const Color(0xFFD97706),
                      title: 'Badges',
                      subtitle: 'Collect badges & show off',
                      onTap: () => _showComingSoon('Badges'),
                    ),
                    Divider(
                      height: 1,
                      color: _cardBorder.withValues(alpha: 0.7),
                    ),
                    _ProfileMenuTile(
                      icon: Icons.language_rounded,
                      iconBg: const Color(0xFF059669),
                      title: 'Language',
                      subtitle: 'Choose your preferred language',
                      trailingText: 'English',
                      onTap: () => _showComingSoon('Language Settings'),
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

class _ProfileQuickTile extends StatelessWidget {
  const _ProfileQuickTile({
    required this.icon,
    required this.color,
    required this.iconBg,
    required this.label,
    required this.onTap,
    this.badgeText,
  });

  final IconData icon;
  final Color color;
  final Color iconBg;
  final String label;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            if (badgeText != null)
              Positioned(
                top: -4,
                right: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badgeText!,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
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

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badgeCount,
    this.trailingText,
  });

  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? badgeCount;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconBg, size: 21),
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
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (badgeCount != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  badgeCount!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(width: 4),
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
