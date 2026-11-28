import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_card.dart';
import '../../../core/widgets/pz_empty_state.dart';

/// Incoming and sent friend requests management screen.
class FriendRequestsScreen extends StatefulWidget {
  const FriendRequestsScreen({super.key});

  @override
  State<FriendRequestsScreen> createState() => _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends State<FriendRequestsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _incoming = [];
  List<Map<String, dynamic>> _sent = [];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    if (ApiClient.currentUser == null) return;
    setState(() => _isLoading = true);
    try {
      final data = await ApiClient.getFriendRequests();
      if (!mounted) return;
      setState(() {
        _incoming = data['incoming'] ?? [];
        _sent = data['sent'] ?? [];
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _respond(int index, String requestId, String action, String name) async {
    try {
      await ApiClient.respondFriendRequest(requestId: requestId, action: action);
      if (!mounted) return;
      setState(() => _incoming.removeAt(index));
      if (action == 'accept') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name added to friends!')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Friend Requests',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : _incoming.isEmpty && _sent.isEmpty
                ? const PZEmptyState(
                    icon: Icons.mark_email_read_outlined,
                    title: 'No pending requests',
                    subtitle: 'You are all caught up on friend requests.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadRequests,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_incoming.isNotEmpty) ...[
                          const Text(
                            'Incoming Requests',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...List.generate(_incoming.length, (index) {
                            final req = _incoming[index];
                            final name = req['display_name'] as String? ??
                                'ID: ${req['public_id'] ?? 'Player'}';
                            final initials = name.length >= 2
                                ? name.substring(0, 2).toUpperCase()
                                : 'PL';
                            final level = req['level'] ?? 1;
                            final reqId = req['id'] as String;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: PZCard(
                                child: Row(
                                  children: [
                                    PZAvatar(initials: initials, size: 46),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            'Lv.$level • Wants to be friends',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _respond(index, reqId, 'reject', name),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        color: AppColors.error,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          _respond(index, reqId, 'accept', name),
                                      icon: const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 16),
                        ],
                        if (_sent.isNotEmpty) ...[
                          const Text(
                            'Sent Requests',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...List.generate(_sent.length, (index) {
                            final req = _sent[index];
                            final name = req['display_name'] as String? ??
                                'ID: ${req['public_id'] ?? 'Player'}';
                            final initials = name.length >= 2
                                ? name.substring(0, 2).toUpperCase()
                                : 'PL';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: PZCard(
                                child: Row(
                                  children: [
                                    PZAvatar(initials: initials, size: 44),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      'Pending',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
      ),
    );
  }
}
