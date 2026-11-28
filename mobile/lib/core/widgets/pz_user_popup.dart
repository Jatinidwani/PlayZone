import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/profile/screens/profile_view_screen.dart';
import '../../features/social/screens/friends_screen.dart';
import '../../features/social/screens/private_chat_screen.dart';
import '../services/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'pz_avatar.dart';
import 'pz_gift_sheet.dart';

/// Shows a WePlay-style dark mini-profile popup when tapping any user.
Future<void> showUserMiniProfilePopup(
  BuildContext context, {
  required String userId,
  required String displayName,
  required String initials,
  String publicId = '62409162',
  String? avatarUrl,
  int level = 1,
  String? familyName = 'PLAYZONE',
  String? roomId,
  VoidCallback? onModerateTap,
  ValueChanged<Map<String, dynamic>>? onGiftSent,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return _UserMiniProfileDialog(
        parentContext: context,
        dialogContext: dialogCtx,
        userId: userId,
        displayName: displayName,
        initials: initials,
        publicId: publicId,
        avatarUrl: avatarUrl,
        level: level,
        familyName: familyName,
        roomId: roomId,
        onModerateTap: onModerateTap,
        onGiftSent: onGiftSent,
      );
    },
  );
}

class _UserMiniProfileDialog extends StatefulWidget {
  const _UserMiniProfileDialog({
    required this.parentContext,
    required this.dialogContext,
    required this.userId,
    required this.displayName,
    required this.initials,
    required this.publicId,
    this.avatarUrl,
    required this.level,
    this.familyName,
    this.roomId,
    this.onModerateTap,
    this.onGiftSent,
  });

  final BuildContext parentContext;
  final BuildContext dialogContext;
  final String userId;
  final String displayName;
  final String initials;
  final String publicId;
  final String? avatarUrl;
  final int level;
  final String? familyName;
  final String? roomId;
  final VoidCallback? onModerateTap;
  final ValueChanged<Map<String, dynamic>>? onGiftSent;

  @override
  State<_UserMiniProfileDialog> createState() => _UserMiniProfileDialogState();
}

class _UserMiniProfileDialogState extends State<_UserMiniProfileDialog> {
  String _friendshipStatus = 'none';
  late String _publicId = widget.publicId;
  late int _level = widget.level;
  bool _sendingReq = false;

  bool get _isMe => widget.userId == ApiClient.currentUser?.id;

  @override
  void initState() {
    super.initState();
    if (!_isMe && ApiClient.currentUser != null) {
      _loadStatus();
    } else if (_isMe && ApiClient.currentUser != null) {
      _publicId = ApiClient.currentUser!.publicId;
      _level = ApiClient.currentUser!.level;
    }
  }

  Future<void> _loadStatus() async {
    try {
      final data = await ApiClient.getUserProfile(widget.userId);
      final user = data['user'] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        _friendshipStatus = data['friendshipStatus'] as String? ?? 'none';
        if (user != null) {
          _publicId = user['publicId']?.toString() ?? _publicId;
          _level = (user['level'] as num?)?.toInt() ?? _level;
        }
      });
    } catch (_) {}
  }

  void _openProfileView() {
    Navigator.pop(widget.dialogContext);
    Navigator.of(widget.parentContext).push(
      MaterialPageRoute(
        builder: (_) => ProfileViewScreen(
          targetUserId: widget.userId,
          displayName: widget.displayName,
          initials: widget.initials,
          avatarUrl: widget.avatarUrl,
          userId: _publicId,
          level: _level,
          squadName: widget.familyName ?? 'PLAYZONE',
          isOwnProfile: _isMe,
        ),
      ),
    );
  }

  void _openChat() {
    Navigator.pop(widget.dialogContext);
    if (_isMe) {
      Navigator.of(widget.parentContext).push(
        MaterialPageRoute(builder: (_) => const FriendsScreen()),
      );
      return;
    }
    Navigator.of(widget.parentContext).push(
      MaterialPageRoute(
        builder: (_) => PrivateChatScreen(
          friendId: widget.userId,
          friendName: widget.displayName,
          friendInitials: widget.initials,
          isOnline: true,
        ),
      ),
    );
  }

  Future<void> _sendFriendRequest() async {
    if (ApiClient.currentUser == null || _sendingReq) return;
    setState(() => _sendingReq = true);
    try {
      await ApiClient.sendFriendRequest(widget.userId);
      if (!mounted) return;
      setState(() {
        _friendshipStatus = 'pending_sent';
        _sendingReq = false;
      });
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
          SnackBar(
            content: Text('Friend request sent to ${widget.displayName}!'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingReq = false);
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.of(widget.parentContext).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showChatInsteadOfAdd = _isMe ||
        _friendshipStatus == 'accepted' ||
        _friendshipStatus == 'pending_sent';

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusSheet),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Container(
                  height: 110,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: AppColors.primaryGradient,
                  ),
                ),
                if (widget.onModerateTap != null)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton(
                      onPressed: () {
                        Navigator.pop(widget.dialogContext);
                        widget.onModerateTap!();
                      },
                      icon: const Icon(
                        Icons.shield_outlined,
                        color: AppColors.textPrimary,
                      ),
                      tooltip: 'Moderate',
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: _openProfileView,
                        child: PZAvatar(
                          initials: widget.initials,
                          avatarUrl: widget.avatarUrl ??
                              (_isMe ? ApiClient.currentUser?.avatarUrl : null),
                          size: 62,
                          isOnline: true,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: AppColors.secondary),
                                  ),
                                  child: Text(
                                    'Lv.$_level',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ),
                                if (widget.familyName != null &&
                                    widget.familyName!.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                      border:
                                          Border.all(color: AppColors.warning),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.shield_rounded,
                                          size: 12,
                                          color: AppColors.warning,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          widget.familyName!,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: _publicId),
                                );
                                ScaffoldMessenger.of(widget.parentContext)
                                    .showSnackBar(
                                  SnackBar(
                                    content: Text('ID $_publicId copied!'),
                                  ),
                                );
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'ID: $_publicId',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.copy_rounded,
                                    size: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Bottom Action Buttons: Profile, Add Friend/Chat, Send Gift
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _CircularPopupAction(
                        icon: Icons.person_outline_rounded,
                        label: 'Profile',
                        color: const Color(0xFF0EA5E9),
                        onTap: _openProfileView,
                      ),
                      if (showChatInsteadOfAdd)
                        _CircularPopupAction(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: 'Chat',
                          color: AppColors.secondary,
                          onTap: _openChat,
                        )
                      else
                        _CircularPopupAction(
                          icon: Icons.person_add_alt_1_rounded,
                          label: _sendingReq ? 'Adding...' : 'Add Friend',
                          color: AppColors.secondary,
                          onTap: _sendFriendRequest,
                        ),
                      _CircularPopupAction(
                        icon: Icons.card_giftcard_rounded,
                        label: 'Send Gift',
                        color: AppColors.primary,
                        onTap: () {
                          Navigator.pop(widget.dialogContext);
                          showGiftPickerSheet(
                            widget.parentContext,
                            receiverId: widget.userId,
                            receiverName: widget.displayName,
                            roomId: widget.roomId,
                            onGiftSent: widget.onGiftSent,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircularPopupAction extends StatelessWidget {
  const _CircularPopupAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: AppColors.textPrimary, size: 26),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
