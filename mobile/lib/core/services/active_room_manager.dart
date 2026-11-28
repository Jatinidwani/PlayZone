import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:material_ui/material_ui.dart';

import 'api_client.dart';
import 'socket_service.dart';

/// Holds the currently joined Voice Room so users can minimize & re-enter.
class ActiveRoomSession {
  const ActiveRoomSession({
    this.roomId,
    this.roomCode,
    required this.roomTitle,
    required this.category,
    required this.isPrivate,
    this.isAdvance = false,
    this.coverUrl = '',
    this.backgroundKey = 'brief',
    this.roomMode = 'normal',
    this.videoId = '',
    this.region = 'India',
    this.expToday = 0,
    this.totalExp = 0,
    this.membersCount = 0,
    this.followersCount = 0,
    this.isMember = false,
    this.isFollowing = false,
    this.admins = const [],
    this.announcement = 'Welcome to the room! Be respectful and have fun.',
    this.banTextChat = false,
    this.hostId,
    required this.hostName,
    this.hostAvatarUrl,
    this.livekitUrl,
    this.livekitToken,
    this.userRole = 'member',
  });

  final String? roomId;
  final String? roomCode;
  final String roomTitle;
  final String category;
  final bool isPrivate;
  final bool isAdvance;
  final String coverUrl;
  final String backgroundKey;
  final String roomMode;
  final String videoId;
  final String region;
  final int expToday;
  final int totalExp;
  final int membersCount;
  final int followersCount;
  final bool isMember;
  final bool isFollowing;
  final List<Map<String, dynamic>> admins;
  final String announcement;
  final bool banTextChat;
  final String? hostId;
  final String hostName;
  final String? hostAvatarUrl;
  final String? livekitUrl;
  final String? livekitToken;
  final String userRole;

  bool get isOwner {
    final myId = ApiClient.currentUser?.id;
    return userRole == 'owner' || (myId != null && myId == hostId);
  }
}

/// Global singleton tracking minimized/active Voice Room state across tabs.
class ActiveRoomManager extends ChangeNotifier {
  ActiveRoomManager._();

  static final ActiveRoomManager instance = ActiveRoomManager._();

  ActiveRoomSession? _activeRoom;
  bool _isMinimized = false;

  lk.Room? lkRoom;
  lk.EventsListener<lk.RoomEvent>? lkListener;
  bool isMicOn = false;
  bool isSpeakerOn = true;

  ActiveRoomSession? get activeRoom => _activeRoom;
  bool get isMinimized => _isMinimized && _activeRoom != null;

  void setActive(ActiveRoomSession session) {
    _activeRoom = session;
    _isMinimized = false;
    notifyListeners();
  }

  void updateSession(ActiveRoomSession session) {
    _activeRoom = session;
    notifyListeners();
  }

  void minimize() {
    if (_activeRoom == null) return;
    _isMinimized = true;
    notifyListeners();
  }

  void restore() {
    if (_activeRoom == null) return;
    _isMinimized = false;
    notifyListeners();
  }

  void clear() {
    _activeRoom = null;
    _isMinimized = false;
    notifyListeners();
  }

  Future<void> disposeLiveKit() async {
    try {
      await lkRoom?.localParticipant?.setMicrophoneEnabled(false);
    } catch (_) {}
    lkListener?.dispose();
    lkListener = null;
    try {
      await lkRoom?.disconnect();
      await lkRoom?.dispose();
    } catch (_) {}
    lkRoom = null;
    isMicOn = false;
    isSpeakerOn = true;
  }

  Future<void> exitActiveRoom() async {
    final room = _activeRoom;
    clear();
    await disposeLiveKit();
    if (room?.roomId != null) {
      SocketService.leaveVoiceRoomSocket(room!.roomId!);
      if (room.isOwner) {
        if (room.isAdvance) {
          try {
            await ApiClient.updateVoiceRoomSettings(
              roomId: room.roomId!,
              videoId: '',
            );
          } catch (_) {}
        } else {
          try {
            await ApiClient.deleteVoiceRoom(room.roomId!);
          } catch (_) {}
        }
      }
    }
  }

  /// Prompts the user to exit their current room before entering a different room.
  Future<bool> confirmSwitchRoomIfNeeded(
    BuildContext context, {
    String? targetRoomId,
  }) async {
    final active = _activeRoom;
    if (active == null) return true;
    if (targetRoomId != null && active.roomId == targetRoomId) {
      return true;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsAlignment: MainAxisAlignment.center,
        content: const Text(
          'By entering this room you will exit from current room\nConfirm?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;
    await exitActiveRoom();
    return true;
  }
}
