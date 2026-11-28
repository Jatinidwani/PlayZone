import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';

/// Select joined room members (not followers) to promote as Advance Room Admins.
class AddAdminMembersScreen extends StatefulWidget {
  const AddAdminMembersScreen({super.key, required this.roomId});

  final String roomId;

  @override
  State<AddAdminMembersScreen> createState() => _AddAdminMembersScreenState();
}

class _AddAdminMembersScreenState extends State<AddAdminMembersScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  List<Map<String, dynamic>> _members = [];
  final Set<String> _selectedIds = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() => _loading = true);
    try {
      final list = await ApiClient.getRoomMembers(widget.roomId);
      if (!mounted) return;
      setState(() {
        _members = list.where((m) => m['isAdmin'] != true).toList();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmAdd() async {
    if (_selectedIds.isEmpty) return;
    setState(() => _saving = true);
    try {
      final admins = await ApiClient.addRoomAdmins(
        widget.roomId,
        _selectedIds.toList(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(admins);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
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
              child: Column(
                children: [
                  // Top Bar with right-side Confirm button
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 16, 8),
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
                        const Expanded(
                          child: Text(
                            'Select Members',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _inkPrimary,
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: (_selectedIds.isEmpty || _saving)
                              ? null
                              : _confirmAdd,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accentIndigo,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFCBD5E1),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Confirm',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: _accentIndigo,
                            ),
                          )
                        : _members.isEmpty
                            ? const Center(
                                child: Text(
                                  'No members',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: _inkSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                itemCount: _members.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 1,
                                  color: _cardBorder.withValues(alpha: 0.7),
                                ),
                                itemBuilder: (context, index) {
                                  final m = _members[index];
                                  final uid = m['id']?.toString() ?? '';
                                  final name = m['displayName'] as String? ??
                                      'Member';
                                  final initials = name.length >= 2
                                      ? name.substring(0, 2).toUpperCase()
                                      : 'MB';
                                  final avatarUrl = m['avatarUrl'] as String?;
                                  final checked = _selectedIds.contains(uid);

                                  return GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        if (checked) {
                                          _selectedIds.remove(uid);
                                        } else {
                                          _selectedIds.add(uid);
                                        }
                                      });
                                    },
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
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
                                            child: Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: _inkPrimary,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: checked
                                                  ? _accentIndigo
                                                  : Colors.white,
                                              border: Border.all(
                                                color: checked
                                                    ? _accentIndigo
                                                    : const Color(0xFFCBD5E1),
                                                width: 1.8,
                                              ),
                                            ),
                                            child: checked
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 16,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
