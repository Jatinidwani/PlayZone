import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../profile/screens/profile_view_screen.dart';

/// Dedicated Find & Add Friends screen (opened from Chats -> user+ -> Add Friends).
class AddFriendsScreen extends StatefulWidget {
  const AddFriendsScreen({super.key});

  @override
  State<AddFriendsScreen> createState() => _AddFriendsScreenState();
}

class _AddFriendsScreenState extends State<AddFriendsScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _players = [];
  final Set<String> _sentIds = {};
  bool _loading = false;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (ApiClient.currentUser == null) return;
    setState(() => _loading = true);
    try {
      final list = await ApiClient.searchPlayers(query.trim());
      if (mounted) setState(() => _players = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openProfile(Map<String, dynamic> p) {
    final uid = p['id']?.toString() ?? '';
    final publicId = p['publicId']?.toString() ?? '';
    final name = p['displayName'] as String? ?? 'Player';
    final initials =
        name.length >= 2 ? name.substring(0, 2).toUpperCase() : 'PL';
    final sig = (p['signature'] as String? ?? '').trim();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileViewScreen(
          targetUserId: uid,
          userId: publicId,
          displayName: name,
          initials: initials,
          avatarUrl: p['avatarUrl'] as String?,
          level: (p['level'] as num?)?.toInt() ?? 1,
          charm: (p['charm'] as num?)?.toInt() ?? 0,
          squadName: p['squadName'] as String? ?? 'PLAYZONE',
          signature: sig.isEmpty
              ? 'This user has not set a signature yet.'
              : sig,
          titles: const [],
          isOwnProfile: false,
        ),
      ),
    );
  }

  Future<void> _searchAndOpenIfExact() async {
    final q = _searchCtrl.text.trim();
    await _search(q);
    if (!mounted || q.length != 8) return;
    final exact = _players.where((p) => p['publicId']?.toString() == q).toList();
    if (exact.isNotEmpty) {
      _openProfile(exact.first);
    }
  }

  Future<void> _sendRequest(String userId, String name) async {
    try {
      await ApiClient.sendFriendRequest(userId);
      if (!mounted) return;
      setState(() => _sentIds.add(userId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Friend request sent to $name!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = ApiClient.currentUser?.id;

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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  children: [
                    Row(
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
                          'Add Friends',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: _accentIndigo,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(8),
                              ],
                              textInputAction: TextInputAction.search,
                              onChanged: _search,
                              onSubmitted: (_) => _searchAndOpenIfExact(),
                              style: const TextStyle(
                                fontSize: 14,
                                color: _inkPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Enter 8-digit User ID...',
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: _inkSecondary,
                                ),
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          if (_searchCtrl.text.isNotEmpty) ...[
                            GestureDetector(
                              onTap: _searchAndOpenIfExact,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF2FF),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Text(
                                  'Search',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _accentIndigo,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                _search('');
                              },
                              child: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: _inkSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _loading && _players.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: _accentIndigo,
                              ),
                            )
                          : _players.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No players found',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _inkSecondary,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  itemCount: _players.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: _cardBorder.withValues(alpha: 0.7),
                                  ),
                                  itemBuilder: (context, index) {
                                    final p = _players[index];
                                    final uid = p['id']?.toString() ?? '';
                                    if (uid == myId) {
                                      return const SizedBox.shrink();
                                    }
                                    final name = p['displayName'] as String? ??
                                        'Player';
                                    final publicId =
                                        p['publicId']?.toString() ?? '';
                                    final initials = name.length >= 2
                                        ? name.substring(0, 2).toUpperCase()
                                        : 'PL';
                                    final isOnline = p['isOnline'] == true;
                                    final status =
                                        p['friendshipStatus'] as String? ??
                                            'none';
                                    final isFriend = status == 'accepted';
                                    final sent = _sentIds.contains(uid) ||
                                        status == 'pending_sent';

                                    return GestureDetector(
                                      onTap: () => _openProfile(p),
                                      behavior: HitTestBehavior.opaque,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            PZAvatar(
                                              initials: initials,
                                              avatarUrl:
                                                  p['avatarUrl'] as String?,
                                              size: 48,
                                              isOnline: isOnline,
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
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: _inkPrimary,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    'ID: $publicId',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: _inkSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            GestureDetector(
                                              onTap: (sent || isFriend)
                                                  ? null
                                                  : () =>
                                                      _sendRequest(uid, name),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: (sent || isFriend)
                                                      ? const Color(0xFFE2E8F0)
                                                      : const Color(0xFFEEF2FF),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                ),
                                                child: Text(
                                                  isFriend
                                                      ? 'Friends'
                                                      : sent
                                                          ? 'Sent'
                                                          : 'Add',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: (sent || isFriend)
                                                        ? _inkSecondary
                                                        : _accentIndigo,
                                                  ),
                                                ),
                                              ),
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
      ),
    );
  }
}
