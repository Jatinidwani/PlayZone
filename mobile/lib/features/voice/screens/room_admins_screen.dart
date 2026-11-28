import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import 'add_admin_members_screen.dart';

/// Advance Room "Admins" management screen with bottom full-width "Add Admin" button.
class RoomAdminsScreen extends StatefulWidget {
  const RoomAdminsScreen({
    super.key,
    required this.roomId,
    this.isOwner = true,
  });

  final String roomId;
  final bool isOwner;

  @override
  State<RoomAdminsScreen> createState() => _RoomAdminsScreenState();
}

class _RoomAdminsScreenState extends State<RoomAdminsScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  List<Map<String, dynamic>> _admins = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAdmins();
  }

  Future<void> _loadAdmins() async {
    setState(() => _loading = true);
    try {
      final list = await ApiClient.getRoomAdmins(widget.roomId);
      if (mounted) setState(() => _admins = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _removeAdmin(String uid) async {
    try {
      final list = await ApiClient.removeRoomAdmin(widget.roomId, uid);
      if (mounted) setState(() => _admins = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openAddAdmin() async {
    final updated = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
        builder: (_) => AddAdminMembersScreen(roomId: widget.roomId),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _admins = updated);
    }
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                child: Column(
                  children: [
                    // Centered "Admins" Heading
                    SizedBox(
                      height: 44,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                size: 30,
                                color: _inkPrimary,
                              ),
                            ),
                          ),
                          const Text(
                            'Admins',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: _inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    Expanded(
                      child: _loading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: _accentIndigo,
                              ),
                            )
                          : _admins.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No admins yet',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: _inkSecondary,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: _admins.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: _cardBorder.withValues(alpha: 0.7),
                                  ),
                                  itemBuilder: (context, index) {
                                    final a = _admins[index];
                                    final uid = a['id']?.toString() ?? '';
                                    final name = a['displayName'] as String? ??
                                        'Admin';
                                    final initials = name.length >= 2
                                        ? name.substring(0, 2).toUpperCase()
                                        : 'AD';
                                    final avatarUrl = a['avatarUrl'] as String?;

                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          PZAvatar(
                                            initials: initials,
                                            avatarUrl: avatarUrl,
                                            size: 48,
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
                                                    fontWeight: FontWeight.w700,
                                                    color: _inkPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                const Text(
                                                  'Admin',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: _accentIndigo,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (widget.isOwner)
                                            IconButton(
                                              onPressed: () =>
                                                  _removeAdmin(uid),
                                              icon: const Icon(
                                                Icons.remove_circle_outline,
                                                color: Color(0xFFEF4444),
                                              ),
                                              tooltip: 'Remove Admin',
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                    ),

                    if (widget.isOwner)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: GestureDetector(
                          onTap: _openAddAdmin,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF6D28D9), Color(0xFF2563EB)],
                              ),
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                  color: _accentIndigo.withValues(alpha: 0.28),
                                  blurRadius: 14,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                'Add Admin',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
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
