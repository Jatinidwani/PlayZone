import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import 'profile_view_screen.dart';

/// Profile Visitors / Stats screen showing New Visitors, Total Visitors,
/// visitor list (avatar, name, signature, region), and Clear All confirmation.
class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({super.key});

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends State<VisitorsScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  int _newVisitors = 0;
  int _totalVisitors = 0;
  List<Map<String, dynamic>> _visitors = [];
  bool _loading = true;
  bool _clearing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadVisitors();
  }

  Future<void> _loadVisitors() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.fetchMyVisitors();
      if (!mounted) return;
      final newCount = (data['newVisitors'] as num?)?.toInt() ?? 0;
      final totalCount = (data['totalVisitors'] as num?)?.toInt() ?? 0;
      final list = (data['visitors'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
      setState(() {
        _newVisitors = newCount;
        _totalVisitors = totalCount;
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

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete all?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _inkPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: _inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text(
              'Confirm',
              style: TextStyle(
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _clearing = true);
    try {
      await ApiClient.clearAllVisitors();
      if (!mounted) return;
      setState(() {
        _newVisitors = 0;
        _totalVisitors = 0;
        _visitors = [];
        _clearing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All visitors cleared')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _clearing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  String _initials(String name) {
    final cleaned = name.trim();
    if (cleaned.length >= 2) return cleaned.substring(0, 2).toUpperCase();
    return cleaned.isEmpty ? 'PZ' : cleaned.toUpperCase();
  }

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
          onPressed: () => Navigator.of(context).pop(_totalVisitors),
        ),
        title: const Text(
          'Visitors',
          style: TextStyle(
            color: _inkPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: (_visitors.isEmpty || _clearing) ? null : _confirmClearAll,
            child: _clearing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Clear All',
                    style: TextStyle(
                      color: _visitors.isEmpty
                          ? _inkSecondary.withValues(alpha: 0.45)
                          : const Color(0xFFEF4444),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: _border.withValues(alpha: 0.9)),
        ),
      ),
      body: Column(
        children: [
          // Top Summary: New Visitors + Total Visitors
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              border: Border(
                bottom: BorderSide(color: _border.withValues(alpha: 0.8)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _StatPillCard(
                    label: 'New Visitors',
                    count: _newVisitors,
                    accent: _accentIndigo,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatPillCard(
                    label: 'Total Visitors',
                    count: _totalVisitors,
                    accent: const Color(0xFF0EA5E9),
                  ),
                ),
              ],
            ),
          ),

          // Visitors List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(color: _inkSecondary),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _loadVisitors,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _visitors.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.visibility_off_outlined,
                                    size: 52,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'No visitors yet',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'When players view your profile, they will show up here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: _inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadVisitors,
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: _visitors.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                indent: 76,
                                color: _border.withValues(alpha: 0.7),
                              ),
                              itemBuilder: (_, index) {
                                final v = _visitors[index];
                                final name =
                                    v['displayName'] as String? ?? 'Player';
                                final avatarUrl = v['avatarUrl'] as String?;
                                final signature =
                                    (v['signature'] as String? ?? '').trim();
                                final region =
                                    (v['region'] as String? ?? '🇮🇳 India')
                                        .trim();
                                final timeStr =
                                    _formatTime(v['visitedAt'] as String?);
                                final isNew = v['isSeen'] == false;

                                return InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ProfileViewScreen(
                                          targetUserId:
                                              v['visitorUserId'] as String?,
                                          displayName: name,
                                          initials: _initials(name),
                                          avatarUrl: avatarUrl,
                                          userId: v['publicId'] as String? ?? '',
                                          level:
                                              (v['level'] as num?)?.toInt() ??
                                                  1,
                                          charm:
                                              (v['charm'] as num?)?.toInt() ??
                                                  0,
                                          squadName:
                                              v['squadName'] as String? ??
                                                  'PLAYZONE',
                                          signature: signature,
                                          isOwnProfile: false,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        PZAvatar(
                                          initials: _initials(name),
                                          avatarUrl: avatarUrl,
                                          size: 48,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      name,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isNew) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: _accentIndigo
                                                            .withValues(
                                                          alpha: 0.12,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                      ),
                                                      child: const Text(
                                                        'NEW',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: _accentIndigo,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              if (signature.isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  signature,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: _inkSecondary,
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFF1F5F9,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        6,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      region,
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (timeStr.isNotEmpty) ...[
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      timeStr,
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: _inkSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ],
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
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _StatPillCard extends StatelessWidget {
  const _StatPillCard({
    required this.label,
    required this.count,
    required this.accent,
  });

  final String label;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
