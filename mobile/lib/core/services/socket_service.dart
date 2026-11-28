import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import 'api_client.dart';

/// Singleton Socket.IO client for real-time presence, chat, and notifications.
class SocketService {
  SocketService._();

  static io.Socket? _socket;

  static final _chatReceiveCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _chatErrorCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _userStatusCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _notificationCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomMessageCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomSeatCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomSeatsSyncCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomMembersSyncCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomMemberJoinedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomMemberLeftCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomSeatInviteCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomSettingsCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomAdminsCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomRemovedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomExpCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _gameInviteCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _gameMatchedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _gameStateCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _gameOverCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _gameReactionCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _giftReceivedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomsUpdatedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  static final _roomOwnerChangedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get onChatReceive =>
      _chatReceiveCtrl.stream;
  static Stream<Map<String, dynamic>> get onChatError =>
      _chatErrorCtrl.stream;
  static Stream<Map<String, dynamic>> get onUserStatus =>
      _userStatusCtrl.stream;
  static Stream<Map<String, dynamic>> get onNotification =>
      _notificationCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomMessage =>
      _roomMessageCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomSeatUpdate =>
      _roomSeatCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomSeatsSync =>
      _roomSeatsSyncCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomMembersSync =>
      _roomMembersSyncCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomMemberJoined =>
      _roomMemberJoinedCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomMemberLeft =>
      _roomMemberLeftCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomSeatInvite =>
      _roomSeatInviteCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomSettingsUpdated =>
      _roomSettingsCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomAdminsUpdated =>
      _roomAdminsCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomRemoved =>
      _roomRemovedCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomExpUpdated =>
      _roomExpCtrl.stream;
  static Stream<Map<String, dynamic>> get onGameInvite =>
      _gameInviteCtrl.stream;
  static Stream<Map<String, dynamic>> get onGameMatched =>
      _gameMatchedCtrl.stream;
  static Stream<Map<String, dynamic>> get onGameStateUpdate =>
      _gameStateCtrl.stream;
  static Stream<Map<String, dynamic>> get onGameOver =>
      _gameOverCtrl.stream;
  static Stream<Map<String, dynamic>> get onGameReaction =>
      _gameReactionCtrl.stream;
  static Stream<Map<String, dynamic>> get onGiftReceived =>
      _giftReceivedCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomsUpdated =>
      _roomsUpdatedCtrl.stream;
  static Stream<Map<String, dynamic>> get onRoomOwnerChanged =>
      _roomOwnerChangedCtrl.stream;

  static bool get isConnected => _socket?.connected == true;

  static void connect() {
    final token = ApiClient.token;
    if (token == null || token.isEmpty) return;

    disconnect();

    _socket = io.io(
      ApiClient.baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .enableAutoConnect()
          .build(),
    );

    _socket!.on('chat:receive', (data) {
      if (data is Map) {
        _chatReceiveCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('chat:error', (data) {
      if (data is Map) {
        _chatErrorCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('user:status', (data) {
      if (data is Map) {
        _userStatusCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('notification:new', (data) {
      if (data is Map) {
        _notificationCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:message', (data) {
      if (data is Map) {
        _roomMessageCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:seat_update', (data) {
      if (data is Map) {
        _roomSeatCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:seats_sync', (data) {
      if (data is Map) {
        _roomSeatsSyncCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:members_sync', (data) {
      if (data is Map) {
        _roomMembersSyncCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:member_joined', (data) {
      if (data is Map) {
        _roomMemberJoinedCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:member_left', (data) {
      if (data is Map) {
        _roomMemberLeftCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:seat_invite', (data) {
      if (data is Map) {
        _roomSeatInviteCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:settings_updated', (data) {
      if (data is Map) {
        _roomSettingsCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:admins_updated', (data) {
      if (data is Map) {
        _roomAdminsCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:removed', (data) {
      if (data is Map) {
        _roomRemovedCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('room:exp_updated', (data) {
      if (data is Map) {
        _roomExpCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('game:invite', (data) {
      if (data is Map) {
        _gameInviteCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('game:matched', (data) {
      if (data is Map) {
        _gameMatchedCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('game:state_update', (data) {
      if (data is Map) {
        _gameStateCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('game:over', (data) {
      if (data is Map) {
        _gameOverCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('game:reaction', (data) {
      if (data is Map) {
        _gameReactionCtrl.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('gift:received', (data) {
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        final me = ApiClient.currentUser;
        if (me != null && map['receiverId'] == me.id) {
          final gained = (map['charmGained'] as num?)?.toInt() ?? 0;
          final newCharm = (map['receiverCharm'] as num?)?.toInt() ??
              (me.charm + gained);
          final newCoins = (map['receiverCoins'] as num?)?.toInt();
          final newLevel = (map['receiverLevel'] as num?)?.toInt();
          ApiClient.currentUser = me.copyWithStats(
            charm: newCharm,
            coins: newCoins,
            level: newLevel,
          );
        }
        _giftReceivedCtrl.add(map);
      }
    });

    _socket!.on('rooms:updated', (data) {
      if (data is Map) {
        _roomsUpdatedCtrl.add(Map<String, dynamic>.from(data));
      } else {
        _roomsUpdatedCtrl.add(const {'action': 'refresh'});
      }
    });

    _socket!.on('room:owner_changed', (data) {
      if (data is Map) {
        _roomOwnerChangedCtrl.add(Map<String, dynamic>.from(data));
      }
    });
  }

  static void joinGameQueue(String gameType) {
    _socket?.emit('game:queue_join', {'gameType': gameType});
  }

  static void leaveGameQueue() {
    _socket?.emit('game:queue_leave');
  }

  static void acceptGameInvite({
    required String fromUserId,
    required String fromName,
    required String gameType,
  }) {
    _socket?.emit('game:invite_accept', {
      'fromUserId': fromUserId,
      'fromName': fromName,
      'gameType': gameType,
    });
  }

  static void rollGameDice(String matchId) {
    _socket?.emit('game:roll_dice', {'matchId': matchId});
  }

  static void sendGameReaction(String matchId, String emoji) {
    _socket?.emit('game:reaction', {'matchId': matchId, 'emoji': emoji});
  }

  static void sendMessage({
    required String receiverId,
    required String content,
  }) {
    _socket?.emit('chat:send', {
      'receiverId': receiverId,
      'content': content,
    });
  }

  static void joinVoiceRoomSocket(String roomId) {
    _socket?.emit('room:join', {'roomId': roomId});
  }

  static void leaveVoiceRoomSocket(String roomId) {
    _socket?.emit('room:leave', {'roomId': roomId});
  }

  static void sendRoomMessage(String roomId, String content) {
    _socket?.emit('room:message', {'roomId': roomId, 'content': content});
  }

  static void updateRoomSeat(
    String roomId,
    int seatIndex,
    String action, {
    String? targetUserId,
    String? targetName,
  }) {
    _socket?.emit('room:seat_update', {
      'roomId': roomId,
      'seatIndex': seatIndex,
      'action': action,
      'targetUserId': ?targetUserId,
      'targetName': ?targetName,
    });
  }

  static void inviteToSeat({
    required String roomId,
    required int seatIndex,
    required String targetUserId,
  }) {
    _socket?.emit('room:seat_invite', {
      'roomId': roomId,
      'seatIndex': seatIndex,
      'targetUserId': targetUserId,
    });
  }

  static void disconnect() {
    _socket?.dispose();
    _socket = null;
  }
}
