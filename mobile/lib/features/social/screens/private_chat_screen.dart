import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_gift_sheet.dart';
import '../../profile/screens/profile_view_screen.dart';
import '../../voice/screens/voice_room_screen.dart';
import 'chat_settings_screen.dart';

/// 1-on-1 real-time private chat screen (White Theme) powered by Socket.IO + REST history.
class PrivateChatScreen extends StatefulWidget {
  const PrivateChatScreen({
    super.key,
    this.friendId,
    required this.friendName,
    required this.friendInitials,
    this.friendAvatarUrl,
    required this.isOnline,
  });

  final String? friendId;
  final String friendName;
  final String friendInitials;
  final String? friendAvatarUrl;
  final bool isOnline;

  @override
  State<PrivateChatScreen> createState() => _PrivateChatScreenState();
}

class _PrivateChatScreenState extends State<PrivateChatScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMsg> _messages = [];
  StreamSubscription<Map<String, dynamic>>? _chatSub;
  StreamSubscription<Map<String, dynamic>>? _chatErrSub;
  Timer? _syncTimer;

  late String? _friendAvatarUrl = widget.friendAvatarUrl;
  String _friendshipStatus = 'accepted';
  String? _requestId;
  bool _acceptingFriend = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadPeerMeta();
    _syncTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadHistory(silent: true),
    );
    _chatSub = SocketService.onChatReceive.listen((data) {
      final myId = ApiClient.currentUser?.id;
      final senderId = data['senderId'];
      final receiverId = data['receiverId'];
      if ((senderId == widget.friendId && receiverId == myId) ||
          (senderId == myId && receiverId == widget.friendId)) {
        if (!mounted) return;
        final msgId = data['id']?.toString() ?? '';
        if (msgId.isNotEmpty && _messages.any((m) => m.id == msgId)) return;
        setState(() {
          _messages.add(
            _ChatMsg(
              data['content'] as String? ?? '',
              senderId == myId,
              _formatMsgTime(data['createdAt'] as String?),
              id: msgId,
            ),
          );
        });
        _scrollToBottom();
      }
    });
    _chatErrSub = SocketService.onChatError.listen((data) {
      if (!mounted) return;
      final err = data['error'] as String?;
      if (err != null && err.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _chatSub?.cancel();
    _chatErrSub?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadPeerMeta() async {
    if (widget.friendId == null || ApiClient.currentUser == null) return;
    try {
      final data = await ApiClient.fetchChatSettings(widget.friendId!);
      final peer = data['peer'] as Map<String, dynamic>? ?? {};
      final av = peer['avatarUrl'] as String?;
      if (!mounted) return;
      setState(() {
        if (av != null && av.isNotEmpty) _friendAvatarUrl = av;
        _friendshipStatus =
            data['friendshipStatus'] as String? ?? _friendshipStatus;
        _requestId = data['requestId']?.toString();
      });
    } catch (_) {}
  }

  Future<void> _acceptFriendRequest() async {
    final reqId = _requestId;
    if (reqId == null || reqId.isEmpty || _acceptingFriend) return;
    setState(() => _acceptingFriend = true);
    try {
      await ApiClient.respondFriendRequest(
        requestId: reqId,
        action: 'accept',
      );
      if (!mounted) return;
      setState(() {
        _friendshipStatus = 'accepted';
        _acceptingFriend = false;
      });
      _loadHistory(silent: false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _acceptingFriend = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _loadHistory({bool silent = false}) async {
    if (widget.friendId == null || ApiClient.currentUser == null) return;
    try {
      final history = await ApiClient.getChatHistory(widget.friendId!);
      final myId = ApiClient.currentUser!.id;
      if (!mounted) return;
      if (silent && history.length == _messages.length) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(
            history.map(
              (m) => _ChatMsg(
                m['content'] as String? ?? '',
                m['senderId'] == myId,
                _formatMsgTime(m['createdAt'] as String?),
                id: m['id']?.toString() ?? '',
              ),
            ),
          );
      });
      if (!silent) _scrollToBottom();
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  String _formatMsgTime(String? iso) {
    final dt = (iso != null && iso.isNotEmpty)
        ? (DateTime.tryParse(iso)?.toLocal() ?? DateTime.now())
        : DateTime.now();
    final hour24 = dt.hour;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = hour24 >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  static const String _roomInvitePrefix = '__ROOM_INVITE__:';

  Map<String, dynamic>? _parseRoomInvite(String text) {
    if (!text.startsWith(_roomInvitePrefix)) return null;
    try {
      final raw = text.substring(_roomInvitePrefix.length);
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Future<void> _joinInvitedRoom(Map<String, dynamic> invite) async {
    final roomId = (invite['roomId'] as String? ?? '').trim();
    final roomCode = (invite['roomCode'] as String? ?? '').trim();
    final isPrivate = invite['isPrivate'] == true;
    String? pin;

    if (isPrivate) {
      final pinCtrl = TextEditingController();
      pin = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Enter Room PIN',
            style: TextStyle(color: _inkPrimary),
          ),
          content: TextField(
            controller: pinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            style: const TextStyle(color: _inkPrimary),
            decoration: const InputDecoration(hintText: '4-digit PIN'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, pinCtrl.text.trim()),
              child: const Text('Join'),
            ),
          ],
        ),
      );
      if (pin == null || pin.isEmpty) return;
    }

    try {
      final joinData = roomId.isNotEmpty
          ? await ApiClient.joinVoiceRoom(roomId, pin: pin)
          : await ApiClient.joinVoiceRoomByCode(roomCode, pin: pin);
      if (!mounted) return;
      final roomMap = joinData['room'] as Map<String, dynamic>? ?? {};
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceRoomScreen(
            roomId: roomMap['id'] as String?,
            roomCode: roomMap['roomCode'] as String? ?? roomCode,
            roomTitle: roomMap['title'] as String? ??
                (invite['roomTitle'] as String? ?? 'Voice Room'),
            category: roomMap['category'] as String? ??
                (invite['roomTag'] as String? ?? 'Gaming'),
            isPrivate: roomMap['isPrivate'] == true,
            isAdvance: roomMap['isAdvance'] == true,
            coverUrl: roomMap['coverUrl'] as String? ??
                (invite['coverUrl'] as String? ?? ''),
            backgroundKey: roomMap['backgroundKey'] as String? ?? 'brief',
            roomMode: roomMap['roomMode'] as String? ?? 'normal',
            videoId: roomMap['videoId'] as String? ?? '',
            region: roomMap['region'] as String? ?? 'India',
            expToday: (roomMap['expToday'] as num?)?.toInt() ?? 0,
            totalExp: (roomMap['totalExp'] as num?)?.toInt() ?? 0,
            membersCount: (roomMap['membersCount'] as num?)?.toInt() ?? 0,
            followersCount: (roomMap['followersCount'] as num?)?.toInt() ?? 0,
            isMember: roomMap['isMember'] == true,
            isFollowing: roomMap['isFollowing'] == true,
            admins: ((roomMap['admins'] as List<dynamic>?) ?? const [])
                .cast<Map<String, dynamic>>(),
            announcement: roomMap['announcement'] as String? ??
                'Welcome to the room! Be respectful and have fun.',
            banTextChat: roomMap['banTextChat'] == true,
            hostId: roomMap['hostId'] as String?,
            hostName: roomMap['hostName'] as String? ?? 'Host',
            hostAvatarUrl: roomMap['hostAvatarUrl'] as String?,
            livekitUrl: joinData['livekitUrl'] as String?,
            livekitToken: joinData['token'] as String?,
            userRole: joinData['role'] as String? ?? 'member',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Widget _buildRoomInviteCard(Map<String, dynamic> invite) {
    final title = (invite['roomTitle'] as String? ?? 'Voice Room').trim();
    final tag = (invite['roomTag'] as String? ?? 'Gaming').trim();
    final code = (invite['roomCode'] as String? ?? '').trim();
    final coverUrl = (invite['coverUrl'] as String? ?? '').trim();

    return InkWell(
      onTap: () => _joinInvitedRoom(invite),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 244,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _accentIndigo.withValues(alpha: 0.3),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "I'm having fun in Voice Room, join me.",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: coverUrl.isNotEmpty
                      ? Image.network(
                          ApiClient.resolveImageUrl(coverUrl),
                          width: 50,
                          height: 50,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => _fallbackRoomThumb(title),
                        )
                      : _fallbackRoomThumb(title),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _accentIndigo.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              tag,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _accentIndigo,
                              ),
                            ),
                          ),
                          if (code.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'ID:$code',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: _inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackRoomThumb(String title) {
    final ch = title.trim().isEmpty ? 'R' : title.trim()[0].toUpperCase();
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF0EA5E9)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        ch,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();

    if (widget.friendId != null && ApiClient.currentUser != null) {
      try {
        final msg = await ApiClient.sendPrivateMessage(
          friendId: widget.friendId!,
          content: text,
        );
        if (!mounted) return;
        final msgId = msg['id']?.toString() ?? '';
        if (msgId.isEmpty || !_messages.any((m) => m.id == msgId)) {
          setState(() {
            _messages.add(
              _ChatMsg(
                msg['content'] as String? ?? text,
                true,
                _formatMsgTime(msg['createdAt'] as String?),
                id: msgId,
              ),
            );
          });
          _scrollToBottom();
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } else {
      setState(() {
        _messages.add(_ChatMsg(text, true, _formatMsgTime(null)));
      });
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ApiClient.currentUser;
    final myInitials = me?.initials ?? 'ME';
    final myAvatarUrl = me?.avatarUrl;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: GestureDetector(
          onTap: widget.friendId != null
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProfileViewScreen(
                        targetUserId: widget.friendId,
                        displayName: widget.friendName,
                        initials: widget.friendInitials,
                        avatarUrl: _friendAvatarUrl,
                        isOwnProfile: false,
                      ),
                    ),
                  );
                }
              : null,
          child: Row(
            children: [
              PZAvatar(
                initials: widget.friendInitials,
                avatarUrl: _friendAvatarUrl,
                size: 36,
                isOnline: widget.isOnline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.friendName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                    Text(
                      widget.isOnline ? 'Online' : 'Offline',
                      style: TextStyle(
                        fontSize: 11,
                        color: widget.isOnline
                            ? const Color(0xFF10B981)
                            : _inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Chat Setting',
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: _inkPrimary,
              size: 24,
            ),
            onPressed: widget.friendId == null
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatSettingsScreen(
                          friendId: widget.friendId!,
                          friendName: widget.friendName,
                          friendInitials: widget.friendInitials,
                          friendAvatarUrl: _friendAvatarUrl,
                        ),
                      ),
                    );
                  },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: _border.withValues(alpha: 0.9)),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_friendshipStatus == 'pending_received' && _requestId != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFFEEF2FF),
                  border: Border(bottom: BorderSide(color: _border)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_add_alt_1_rounded,
                      color: _accentIndigo,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${widget.friendName} added you as a friend',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _inkPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed:
                          _acceptingFriend ? null : _acceptFriendRequest,
                      style: TextButton.styleFrom(
                        backgroundColor: _accentIndigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        _acceptingFriend ? '...' : 'Add Back',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final invite = _parseRoomInvite(msg.text);

                  final avatar = PZAvatar(
                    initials: msg.isMe ? myInitials : widget.friendInitials,
                    avatarUrl: msg.isMe ? myAvatarUrl : _friendAvatarUrl,
                    size: 34,
                  );

                  final bubble = Column(
                    crossAxisAlignment: msg.isMe
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      invite != null
                          ? _buildRoomInviteCard(invite)
                          : Container(
                              constraints: const BoxConstraints(maxWidth: 240),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: msg.isMe ? _accentIndigo : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: msg.isMe
                                    ? null
                                    : Border.all(color: _border),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                msg.text,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: msg.isMe ? Colors.white : _inkPrimary,
                                ),
                              ),
                            ),
                      if (msg.time.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          msg.time,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: _inkSecondary,
                          ),
                        ),
                      ],
                    ],
                  );

                  return Row(
                    mainAxisAlignment: msg.isMe
                        ? MainAxisAlignment.end
                        : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: msg.isMe
                        ? [
                            Flexible(child: bubble),
                            const SizedBox(width: 8),
                            avatar,
                          ]
                        : [
                            avatar,
                            const SizedBox(width: 8),
                            Flexible(child: bubble),
                          ],
                  );
                },
              ),
            ),

            // Bottom White Input Bar with Gift + "+" + Send
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onSubmitted: (_) => _send(),
                      style: const TextStyle(color: _inkPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'Message ${widget.friendName}...',
                        hintStyle: const TextStyle(color: _inkSecondary),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  if (widget.friendId != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Send Gift',
                      onPressed: () {
                        showGiftPickerSheet(
                          context,
                          receiverId: widget.friendId!,
                          receiverName: widget.friendName,
                        );
                      },
                      icon: const Icon(
                        Icons.card_giftcard_rounded,
                        color: Color(0xFFF59E0B),
                        size: 24,
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'More',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Coming soon!')),
                      );
                    },
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: _inkSecondary,
                      size: 24,
                    ),
                  ),
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: _accentIndigo,
                    child: IconButton(
                      onPressed: _send,
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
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

class _ChatMsg {
  const _ChatMsg(this.text, this.isMe, this.time, {this.id = ''});

  final String id;
  final String text;
  final bool isMe;
  final String time;
}
