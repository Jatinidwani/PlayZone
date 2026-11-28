import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:material_ui/material_ui.dart';

import '../../../core/services/active_room_manager.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_gift_overlay.dart';
import '../../../core/widgets/pz_gift_sheet.dart';
import '../../../core/widgets/pz_user_popup.dart';
import '../../../core/widgets/pz_youtube_player.dart';
import 'advance_room_level_screen.dart';
import 'room_settings_screen.dart';

/// Live voice room UI connected to LiveKit audio, Socket.IO room chat, and moderation.
class VoiceRoomScreen extends StatefulWidget {
  const VoiceRoomScreen({
    super.key,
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

  @override
  State<VoiceRoomScreen> createState() => _VoiceRoomScreenState();
}

class _VoiceRoomScreenState extends State<VoiceRoomScreen> {
  final _chatController = TextEditingController();
  lk.Room? _lkRoom;
  lk.EventsListener<lk.RoomEvent>? _lkListener;
  Set<String> _activeSpeakerIds = {};
  bool _isMicOn = false;
  bool _isSpeakerOn = true;
  bool _lkConnected = false;
  bool _isExiting = false;

  StreamSubscription<Map<String, dynamic>>? _msgSub;
  StreamSubscription<Map<String, dynamic>>? _seatSub;
  StreamSubscription<Map<String, dynamic>>? _seatsSyncSub;
  StreamSubscription<Map<String, dynamic>>? _membersSyncSub;
  StreamSubscription<Map<String, dynamic>>? _memberJoinedSub;
  StreamSubscription<Map<String, dynamic>>? _memberLeftSub;
  StreamSubscription<Map<String, dynamic>>? _seatInviteSub;
  StreamSubscription<Map<String, dynamic>>? _settingsSub;
  StreamSubscription<Map<String, dynamic>>? _adminsSub;
  StreamSubscription<Map<String, dynamic>>? _removedSub;
  StreamSubscription<Map<String, dynamic>>? _giftSub;
  StreamSubscription<Map<String, dynamic>>? _expSub;
  StreamSubscription<Map<String, dynamic>>? _ownerChangedSub;
  Map<String, dynamic>? _activeGiftAnim;

  late String _roomTitle = widget.roomTitle;
  late String _coverUrl = widget.coverUrl;
  late String _backgroundKey = widget.backgroundKey;
  late String _roomMode = widget.roomMode;
  late String _videoId = widget.videoId;
  late String _category = widget.category;
  late String _announcement = widget.announcement;
  late bool _banTextChat = widget.banTextChat;
  late bool _isPrivate = widget.isPrivate;
  late int _expToday = widget.expToday;
  late int _totalExp = widget.totalExp;
  late int _membersCount = widget.membersCount;

  int get _roomLevel => AdvanceRoomLevelScreen.levelForExp(_totalExp);
  late int _followersCount = widget.followersCount;
  late bool _isMember = widget.isMember;
  late bool _isFollowing = widget.isFollowing;
  late List<Map<String, dynamic>> _admins =
      List<Map<String, dynamic>>.from(widget.admins);

  late _SpeakerSeat _ownerSeat = _SpeakerSeat(
    userId: widget.hostId ?? 'host',
    name: widget.hostName,
    initials: widget.hostName.length >= 2
        ? widget.hostName.substring(0, 2).toUpperCase()
        : 'HZ',
    avatarUrl: widget.hostAvatarUrl ??
        (widget.hostId == ApiClient.currentUser?.id
            ? ApiClient.currentUser?.avatarUrl
            : null),
    role: 'Owner',
    isSpeaking: false,
    isMuted: false,
  );

  // Up to 11 guest mic seats below the locked Owner seat (8 in Normal, 11 in Video = 12 total)
  final List<_SpeakerSeat?> _seats = List<_SpeakerSeat?>.filled(11, null);
  final List<bool> _seatClosed = List<bool>.filled(11, false);
  final List<bool> _seatMuted = List<bool>.filled(11, false);
  final Map<String, String> _roomMembers = {};
  final Map<String, String> _memberAvatars = {};
  List<Map<String, dynamic>> _recommendedRooms = [];
  bool _loadingRecommended = false;

  bool get _isOwner {
    final myId = ApiClient.currentUser?.id;
    return widget.userRole == 'owner' ||
        (myId != null && myId == _ownerSeat.userId);
  }

  bool get _isAdmin {
    final myId = ApiClient.currentUser?.id;
    if (myId == null) return false;
    return _admins.any((a) => (a['id'] ?? '').toString() == myId);
  }

  bool get _canManageRoom => _isOwner || _isAdmin;

  bool get _isSeated {
    if (_isOwner) return true;
    final myId = ApiClient.currentUser?.id;
    if (myId == null) return false;
    return _seats.any((s) => s?.userId == myId);
  }

  Future<void> _enforceSeatMic() async {
    if (!_isSeated && _isMicOn) {
      if (mounted) setState(() => _isMicOn = false);
      ActiveRoomManager.instance.isMicOn = false;
      try {
        await _lkRoom?.localParticipant?.setMicrophoneEnabled(false);
      } catch (_) {}
    }
  }

  void _applySpeakerState(bool speakerOn) {
    final room = _lkRoom;
    if (room == null) return;
    for (final p in room.remoteParticipants.values) {
      for (final pub in p.audioTrackPublications) {
        final track = pub.track;
        if (track is lk.RemoteAudioTrack) {
          if (speakerOn) {
            track.enable();
          } else {
            track.disable();
          }
        }
      }
    }
  }

  bool get _isOwnerAway {
    if (!widget.isAdvance || _isOwner) return false;
    if (_roomMembers.isEmpty) return false;
    return !_roomMembers.containsKey(_ownerSeat.userId);
  }

  bool get _isRoomMicsLockedByAbsence {
    if (!widget.isAdvance || _isOwner || _isAdmin) return false;
    if (_roomMembers.isEmpty) return false;
    if (_roomMembers.containsKey(_ownerSeat.userId)) return false;
    final hasAdmin = _admins.any(
      (a) => _roomMembers.containsKey((a['id'] ?? '').toString()),
    );
    return !hasAdmin;
  }

  Future<void> _loadRecommendedRoomsIfNeeded() async {
    if (!_isRoomMicsLockedByAbsence || _loadingRecommended) return;
    _loadingRecommended = true;
    try {
      final list = await ApiClient.getVoiceRooms(category: 'All');
      final filtered = list
          .where((r) => r['id']?.toString() != widget.roomId)
          .take(3)
          .toList();
      if (!mounted) return;
      setState(() {
        _recommendedRooms = filtered;
        _loadingRecommended = false;
      });
    } catch (_) {
      _loadingRecommended = false;
    }
  }

  Future<void> _joinRecommendedRoom(Map<String, dynamic> r) async {
    final targetId = r['id']?.toString() ?? '';
    if (targetId.isEmpty) return;
    try {
      String? pin;
      if (r['isPrivate'] == true) {
        final pinCtrl = TextEditingController();
        pin = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Enter Room PIN'),
            content: TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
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

      final joinData = await ApiClient.joinVoiceRoom(targetId, pin: pin);
      if (!mounted) return;
      await ActiveRoomManager.instance.exitActiveRoom();
      if (!mounted) return;
      final roomMap = joinData['room'] as Map<String, dynamic>? ?? {};
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VoiceRoomScreen(
            roomId: roomMap['id'] as String?,
            roomCode: roomMap['roomCode'] as String?,
            roomTitle: roomMap['title'] as String? ?? 'Voice Room',
            category: roomMap['category'] as String? ?? 'Gaming',
            isPrivate: roomMap['isPrivate'] == true,
            isAdvance: roomMap['isAdvance'] == true,
            coverUrl: roomMap['coverUrl'] as String? ?? '',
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

  Widget _buildOwnerAvatar({required double size}) {
    final avatar = PZAvatar(
      initials: _ownerSeat.initials,
      avatarUrl: _ownerSeat.avatarUrl,
      size: size,
      isSpeaking: !_ownerSeat.isMuted &&
          !_isOwnerAway &&
          (_isOwner ? _isMicOn : _ownerSeat.isSpeaking),
    );
    if (!_isOwnerAway) return avatar;
    return Stack(
      alignment: Alignment.center,
      children: [
        avatar,
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.62),
          ),
          alignment: Alignment.center,
          child: Text(
            'Leave',
            style: TextStyle(
              color: Colors.white,
              fontSize: size >= 60 ? 12.5 : 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }

  final List<(String, String)> _messages = [
    ('System', 'Joined voice room. Tap an empty seat to speak!'),
  ];

  @override
  void initState() {
    super.initState();
    _initRoom();
  }

  ActiveRoomSession _buildSessionSnapshot() {
    return ActiveRoomSession(
      roomId: widget.roomId,
      roomCode: widget.roomCode,
      roomTitle: _roomTitle,
      category: _category,
      isPrivate: _isPrivate,
      isAdvance: widget.isAdvance,
      coverUrl: _coverUrl,
      backgroundKey: _backgroundKey,
      roomMode: _roomMode,
      videoId: _videoId,
      region: widget.region,
      expToday: _expToday,
      totalExp: _totalExp,
      membersCount: _membersCount,
      followersCount: _followersCount,
      isMember: _isMember,
      isFollowing: _isFollowing,
      admins: List<Map<String, dynamic>>.from(_admins),
      announcement: _announcement,
      banTextChat: _banTextChat,
      hostId: _ownerSeat.userId,
      hostName: _ownerSeat.name,
      hostAvatarUrl: _ownerSeat.avatarUrl,
      livekitUrl: widget.livekitUrl,
      livekitToken: widget.livekitToken,
      userRole: _isOwner ? 'owner' : (_isAdmin ? 'moderator' : widget.userRole),
    );
  }

  Future<void> _initRoom() async {
    ActiveRoomManager.instance.setActive(_buildSessionSnapshot());
    if (widget.roomId != null) {
      SocketService.joinVoiceRoomSocket(widget.roomId!);
      _msgSub = SocketService.onRoomMessage.listen((data) {
        if (data['roomId'] == widget.roomId && mounted) {
          setState(() {
            _messages.add((
              data['senderName'] as String? ?? 'Player',
              data['content'] as String? ?? '',
            ));
          });
        }
      });

      _seatSub = SocketService.onRoomSeatUpdate.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final idx = (data['seatIndex'] as num?)?.toInt();
        final uname =
            data['displayName'] as String? ?? data['username'] as String? ?? 'Player';
        final uid = data['userId'] as String? ?? '';
        final action = data['action'] as String? ?? 'take';
        if (idx == null || idx < 0 || idx >= _seats.length) return;

        setState(() {
          if (action == 'close' || action == 'open') {
            _seatClosed[idx] = action == 'close';
            if (_seatClosed[idx]) _seats[idx] = null;
            return;
          }
          if (action == 'mute' || action == 'unmute') {
            _seatMuted[idx] = action == 'mute';
            final current = _seats[idx];
            if (current != null) {
              _seats[idx] = current.copyWith(isMuted: _seatMuted[idx]);
            }
            return;
          }
          // Owner stays locked on the top Owner seat and never moves to guest seats
          if (uid == _ownerSeat.userId) return;
          for (var i = 0; i < _seats.length; i++) {
            if (_seats[i]?.userId == uid) _seats[i] = null;
          }
          if (action == 'take') {
            final incomingAvatar = data['avatarUrl'] as String?;
            if (incomingAvatar != null && incomingAvatar.isNotEmpty) {
              _memberAvatars[uid] = incomingAvatar;
            }
            final resolvedAvatar = _memberAvatars[uid] ??
                (uid == ApiClient.currentUser?.id
                    ? ApiClient.currentUser?.avatarUrl
                    : null);
            _seats[idx] = _SpeakerSeat(
              userId: uid,
              name: uname,
              initials:
                  uname.length >= 2 ? uname.substring(0, 2).toUpperCase() : 'PL',
              avatarUrl: resolvedAvatar,
              role: 'Speaker',
              isSpeaking: false,
              isMuted: _seatMuted[idx],
            );
          }
        });
      });

      _seatsSyncSub = SocketService.onRoomSeatsSync.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final rawSeats = data['seats'] as List<dynamic>? ?? [];
        final rawClosed = data['closed'] as List<dynamic>? ?? [];
        final rawMuted = data['muted'] as List<dynamic>? ?? [];
        setState(() {
          for (var i = 0; i < _seats.length; i++) {
            _seatClosed[i] = i < rawClosed.length && rawClosed[i] == true;
            _seatMuted[i] = i < rawMuted.length && rawMuted[i] == true;
            final s = i < rawSeats.length ? rawSeats[i] : null;
            if (s is Map) {
              final uid = s['userId']?.toString() ?? '';
              final uname = s['displayName']?.toString() ?? 'Player';
              final av = s['avatarUrl']?.toString() ?? '';
              if (av.isNotEmpty) _memberAvatars[uid] = av;
              _seats[i] = _SpeakerSeat(
                userId: uid,
                name: uname,
                initials: uname.length >= 2
                    ? uname.substring(0, 2).toUpperCase()
                    : 'PL',
                avatarUrl: _memberAvatars[uid] ??
                    (uid == ApiClient.currentUser?.id
                        ? ApiClient.currentUser?.avatarUrl
                        : null),
                role: 'Speaker',
                isSpeaking: false,
                isMuted: _seatMuted[i],
              );
            } else {
              _seats[i] = null;
            }
          }
        });
        _enforceSeatMic();
      });

      _membersSyncSub = SocketService.onRoomMembersSync.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final list = data['members'] as List<dynamic>? ?? [];
        setState(() {
          _roomMembers.clear();
          for (final item in list) {
            if (item is Map) {
              final uid = item['userId']?.toString() ?? '';
              final uname =
                  item['displayName']?.toString() ??
                  item['username']?.toString() ??
                  'Player';
              final av = item['avatarUrl']?.toString() ?? '';
              if (uid.isNotEmpty) {
                _roomMembers[uid] = uname;
                if (av.isNotEmpty) _memberAvatars[uid] = av;
              }
            }
          }
        });
        _loadRecommendedRoomsIfNeeded();
      });

      _memberJoinedSub = SocketService.onRoomMemberJoined.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final uid = data['userId']?.toString() ?? '';
        final uname =
            data['displayName']?.toString() ??
            data['username']?.toString() ??
            'Player';
        final av = data['avatarUrl']?.toString() ?? '';
        if (uid.isNotEmpty) {
          setState(() {
            _roomMembers[uid] = uname;
            if (av.isNotEmpty) _memberAvatars[uid] = av;
          });
          _loadRecommendedRoomsIfNeeded();
        }
      });

      _memberLeftSub = SocketService.onRoomMemberLeft.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final uid = data['userId']?.toString() ?? '';
        if (uid.isNotEmpty) {
          setState(() {
            _roomMembers.remove(uid);
            for (var i = 0; i < _seats.length; i++) {
              if (_seats[i]?.userId == uid) _seats[i] = null;
            }
          });
          _loadRecommendedRoomsIfNeeded();
        }
      });

      _seatInviteSub = SocketService.onRoomSeatInvite.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final seatIndex = (data['seatIndex'] as num?)?.toInt();
        final fromName =
            data['fromName'] as String? ??
            data['fromUsername'] as String? ??
            _ownerSeat.name;
        if (seatIndex != null && seatIndex >= 0 && seatIndex < _seats.length) {
          _showSeatInviteDialog(seatIndex, fromName);
        }
      });

      _settingsSub = SocketService.onRoomSettingsUpdated.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        setState(() {
          if (data['title'] != null) _roomTitle = data['title'] as String;
          if (data['coverUrl'] != null) _coverUrl = data['coverUrl'] as String;
          if (data['backgroundKey'] != null) {
            _backgroundKey = data['backgroundKey'] as String;
          }
          if (data['roomMode'] != null) {
            _roomMode = data['roomMode'] as String;
          }
          if (data['videoId'] != null) {
            _videoId = data['videoId'] as String;
          }
          if (data['category'] != null) {
            _category = data['category'] as String;
          }
          if (data['announcement'] != null) {
            _announcement = data['announcement'] as String;
          }
          if (data['banTextChat'] != null) {
            _banTextChat = data['banTextChat'] == true;
          }
          if (data['isPrivate'] != null) {
            _isPrivate = data['isPrivate'] == true;
          }
        });
      });

      _adminsSub = SocketService.onRoomAdminsUpdated.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final list = (data['admins'] as List<dynamic>?) ?? const [];
        setState(() {
          _admins = list.cast<Map<String, dynamic>>();
        });
      });

      _expSub = SocketService.onRoomExpUpdated.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final prevLevel = _roomLevel;
        setState(() {
          if (data['expToday'] != null) {
            _expToday = (data['expToday'] as num).toInt();
          }
          if (data['totalExp'] != null) {
            _totalExp = (data['totalExp'] as num).toInt();
          }
        });
        final newLevel = _roomLevel;
        if (newLevel > prevLevel) {
          _showRoomLevelUpDialog(newLevel);
        }
      });

      _removedSub = SocketService.onRoomRemoved.listen((data) {
        if (data['roomId'] == widget.roomId && mounted && !_isExiting) {
          _isExiting = true;
          ActiveRoomManager.instance.clear();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('You were ${data['action']}ed from room')),
          );
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        }
      });

      _giftSub = SocketService.onGiftReceived.listen((data) {
        if (!mounted) return;
        _triggerGiftOverlay(data);
      });

      _ownerChangedSub = SocketService.onRoomOwnerChanged.listen((data) {
        if (data['roomId'] != widget.roomId || !mounted) return;
        final newId = data['newHostId']?.toString() ?? '';
        final newName = data['newHostName'] as String? ?? 'Host';
        final newAvatar = data['newHostAvatarUrl'] as String?;
        if (newId.isEmpty) return;
        final initials = newName.length >= 2
            ? newName.substring(0, 2).toUpperCase()
            : 'PZ';
        setState(() {
          for (var i = 0; i < _seats.length; i++) {
            if (_seats[i]?.userId == newId) {
              _seats[i] = null;
            }
          }
          _ownerSeat = _SpeakerSeat(
            userId: newId,
            name: newName,
            initials: initials,
            role: 'Owner',
            avatarUrl: (newAvatar != null && newAvatar.isNotEmpty)
                ? newAvatar
                : _memberAvatars[newId],
            isSpeaking: _isRemoteSpeaking(newId),
            isMuted: false,
          );
        });
        ActiveRoomManager.instance.updateSession(_buildSessionSnapshot());
      });
    }

    final mgr = ActiveRoomManager.instance;
    if (mgr.lkRoom != null && mgr.activeRoom?.roomId == widget.roomId) {
      final existingRoom = mgr.lkRoom!;
      mgr.lkListener?.dispose();
      final listener = existingRoom.createListener();
      listener
        ..on<lk.ActiveSpeakersChangedEvent>((event) {
          _activeSpeakerIds = event.speakers.map((p) => p.identity).toSet();
          _syncSpeakingStates();
        })
        ..on<lk.TrackMutedEvent>((_) => _syncSpeakingStates())
        ..on<lk.TrackUnmutedEvent>((_) => _syncSpeakingStates())
        ..on<lk.TrackSubscribedEvent>((event) {
          if (!_isSpeakerOn && event.track is lk.RemoteAudioTrack) {
            (event.track as lk.RemoteAudioTrack).disable();
          }
          _syncSpeakingStates();
        });
      mgr.lkListener = listener;
      if (mounted) {
        setState(() {
          _lkRoom = existingRoom;
          _lkListener = listener;
          _lkConnected = true;
          _isMicOn = mgr.isMicOn;
          _isSpeakerOn = mgr.isSpeakerOn;
        });
      }
      _applySpeakerState(mgr.isSpeakerOn);
    } else if (widget.livekitUrl != null && widget.livekitToken != null) {
      try {
        await mgr.disposeLiveKit();
        final room = lk.Room();
        final listener = room.createListener();
        listener
          ..on<lk.ActiveSpeakersChangedEvent>((event) {
            _activeSpeakerIds =
                event.speakers.map((p) => p.identity).toSet();
            _syncSpeakingStates();
          })
          ..on<lk.TrackMutedEvent>((_) => _syncSpeakingStates())
          ..on<lk.TrackUnmutedEvent>((_) => _syncSpeakingStates())
          ..on<lk.TrackSubscribedEvent>((event) {
            if (!_isSpeakerOn && event.track is lk.RemoteAudioTrack) {
              (event.track as lk.RemoteAudioTrack).disable();
            }
            _syncSpeakingStates();
          });
        await room.connect(widget.livekitUrl!, widget.livekitToken!);
        await room.localParticipant?.setMicrophoneEnabled(false);
        mgr.lkRoom = room;
        mgr.lkListener = listener;
        mgr.isMicOn = false;
        mgr.isSpeakerOn = true;
        if (mounted) {
          setState(() {
            _lkRoom = room;
            _lkListener = listener;
            _lkConnected = true;
          });
        }
      } catch (_) {
        // LiveKit optional fallback if running without audio hardware
      }
    }
  }

  bool _isRemoteSpeaking(String userId) {
    if (userId.isEmpty) return false;
    if (_activeSpeakerIds.contains(userId)) return true;
    final p = _lkRoom?.remoteParticipants[userId];
    return p?.isSpeaking == true;
  }

  void _syncSpeakingStates() {
    if (!mounted) return;
    setState(() {
      final ownerSpeaking = _isRemoteSpeaking(_ownerSeat.userId);
      if (_ownerSeat.isSpeaking != ownerSpeaking) {
        _ownerSeat = _ownerSeat.copyWith(isSpeaking: ownerSpeaking);
      }
      for (var i = 0; i < _seats.length; i++) {
        final seat = _seats[i];
        if (seat == null) continue;
        final speaking = _isRemoteSpeaking(seat.userId);
        if (seat.isSpeaking != speaking) {
          _seats[i] = seat.copyWith(isSpeaking: speaking);
        }
      }
    });
  }

  void _showRoomLevelUpDialog(int newLevel) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/badges/level_$newLevel.png',
                width: 120,
                height: 92,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 14),
              const Text(
                'Congratulations!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'This Advance Voice Room has leveled up to Level $newLevel! Keep gifting and celebrating together.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(23),
                    ),
                  ),
                  child: const Text(
                    'Confirm',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _triggerGiftOverlay(Map<String, dynamic> data) {
    final prevLevel = _roomLevel;
    setState(() {
      _activeGiftAnim = data;
      if (data['roomExpToday'] != null) {
        _expToday = (data['roomExpToday'] as num).toInt();
      }
      if (data['roomTotalExp'] != null) {
        _totalExp = (data['roomTotalExp'] as num).toInt();
      }
      final sender = data['senderName'] ?? 'Player';
      final qty = data['quantity'] ?? 1;
      final giftName = data['giftName'] ?? 'Gift';
      final charm = data['charmGained'] ?? 1;
      _messages.add((
        '🎁 $sender',
        'Sent ${qty}x $giftName! Receiver Charm +$charm',
      ));
    });
    final newLevel = _roomLevel;
    if (newLevel > prevLevel && mounted) {
      _showRoomLevelUpDialog(newLevel);
    }
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _activeGiftAnim = null);
    });
  }

  @override
  void dispose() {
    if (widget.roomId != null && !ActiveRoomManager.instance.isMinimized) {
      SocketService.leaveVoiceRoomSocket(widget.roomId!);
    }
    _msgSub?.cancel();
    _seatSub?.cancel();
    _seatsSyncSub?.cancel();
    _membersSyncSub?.cancel();
    _memberJoinedSub?.cancel();
    _memberLeftSub?.cancel();
    _seatInviteSub?.cancel();
    _settingsSub?.cancel();
    _adminsSub?.cancel();
    _removedSub?.cancel();
    _giftSub?.cancel();
    _expSub?.cancel();
    _ownerChangedSub?.cancel();
    if (!ActiveRoomManager.instance.isMinimized) {
      _lkListener?.dispose();
      _lkRoom?.disconnect();
      _lkRoom?.dispose();
    }
    _chatController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    if (_banTextChat && !_isOwner) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Text chat is disabled by room owner')),
      );
      return;
    }
    final text = _chatController.text.trim();
    if (text.isEmpty) return;
    _chatController.clear();

    if (widget.roomId != null) {
      SocketService.sendRoomMessage(widget.roomId!, text);
    } else {
      setState(() => _messages.add(('You', text)));
    }
  }

  Future<void> _toggleMic() async {
    if (!_isSeated) return;
    final next = !_isMicOn;
    setState(() => _isMicOn = next);
    ActiveRoomManager.instance.isMicOn = next;
    try {
      await _lkRoom?.localParticipant?.setMicrophoneEnabled(next);
    } catch (_) {}
  }

  Future<void> _moderate(int seatIndex, _SpeakerSeat seat, String action) async {
    if (widget.roomId == null) return;
    try {
      await ApiClient.moderateVoiceRoom(
        roomId: widget.roomId!,
        targetUserId: seat.userId,
        action: action,
      );
      if (!mounted) return;
      setState(() {
        if (action == 'kick' || action == 'ban') {
          _seats[seatIndex] = null;
        } else if (action == 'mute' || action == 'unmute') {
          _seats[seatIndex] = seat.copyWith(isMuted: action == 'mute');
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$action applied to ${seat.name}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _showModerationSheet(int seatIndex, _SpeakerSeat seat) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${seat.name} (${seat.role})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _ModActionTile(
                icon: seat.isMuted ? Icons.mic_rounded : Icons.mic_off_rounded,
                label: seat.isMuted ? 'Unmute Mic' : 'Mute Mic',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _moderate(seatIndex, seat, seat.isMuted ? 'unmute' : 'mute');
                },
              ),
              _ModActionTile(
                icon: Icons.person_remove_rounded,
                label: 'Kick from Room',
                color: AppColors.warning,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _moderate(seatIndex, seat, 'kick');
                },
              ),
              _ModActionTile(
                icon: Icons.block_rounded,
                label: 'Ban from Room',
                color: AppColors.error,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _moderate(seatIndex, seat, 'ban');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _onEmptySeatTap(int index) {
    if (_canManageRoom) {
      _showOwnerEmptySeatSheet(index);
      return;
    }
    if (_seatClosed[index]) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This seat is closed by the room owner')),
      );
      return;
    }
    final myId = ApiClient.currentUser?.id ?? 'me';
    final alreadySeated = _seats.any((s) => s?.userId == myId);
    if (alreadySeated) {
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          actionsAlignment: MainAxisAlignment.center,
          content: const Text(
            'Switch to this position?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _toggleSeat(index);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      return;
    }
    _toggleSeat(index);
  }

  void _showOwnerEmptySeatSheet(int index) {
    final isClosed = _seatClosed[index];
    final isMuted = _seatMuted[index];
    final myId = ApiClient.currentUser?.id ?? 'me';
    final alreadySeated = _seats.any((s) => s?.userId == myId);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Seat ${index + 1} Options',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (_isAdmin && !_isOwner && !isClosed)
                _ModActionTile(
                  icon: Icons.event_seat_rounded,
                  label: alreadySeated ? 'Switch to this Seat' : 'Take Seat',
                  color: AppColors.primary,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _toggleSeat(index);
                  },
                ),
              _ModActionTile(
                icon: isClosed
                    ? Icons.lock_open_rounded
                    : Icons.lock_outline_rounded,
                label: isClosed ? 'Open Seat' : 'Close Seat',
                color: isClosed ? AppColors.success : AppColors.warning,
                onTap: () {
                  Navigator.pop(sheetContext);
                  final action = isClosed ? 'open' : 'close';
                  setState(() => _seatClosed[index] = !isClosed);
                  if (widget.roomId != null) {
                    SocketService.updateRoomSeat(widget.roomId!, index, action);
                  }
                },
              ),
              _ModActionTile(
                icon: isMuted ? Icons.mic_rounded : Icons.mic_off_rounded,
                label: isMuted ? 'Unmute' : 'Mute',
                onTap: () {
                  Navigator.pop(sheetContext);
                  final action = isMuted ? 'unmute' : 'mute';
                  setState(() => _seatMuted[index] = !isMuted);
                  if (widget.roomId != null) {
                    SocketService.updateRoomSeat(widget.roomId!, index, action);
                  }
                },
              ),
              _ModActionTile(
                icon: Icons.person_add_alt_1_rounded,
                label: 'Invite',
                color: AppColors.primary,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showInviteToSeatSheet(index);
                },
              ),
              _ModActionTile(
                icon: Icons.close_rounded,
                label: 'Cancel',
                color: AppColors.textSecondary,
                onTap: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showInviteToSeatSheet(int seatIndex) {
    final candidates = <String, String>{..._roomMembers};
    for (final s in _seats) {
      if (s != null) candidates[s.userId] = s.name;
    }
    candidates.remove(_ownerSeat.userId);
    final entries = candidates.entries.toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Invite to Seat ${seatIndex + 1}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'No other users in the room right now',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: entries.length,
                    separatorBuilder: (_, _) =>
                        const Divider(color: AppColors.border, height: 1),
                    itemBuilder: (_, i) {
                      final uid = entries[i].key;
                      final uname = entries[i].value;
                      final currentSeatIdx =
                          _seats.indexWhere((s) => s?.userId == uid);
                      final statusText = currentSeatIdx >= 0
                          ? 'On Seat ${currentSeatIdx + 1}'
                          : 'In Audience';

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: PZAvatar(
                          initials: uname.length >= 2
                              ? uname.substring(0, 2).toUpperCase()
                              : 'PL',
                          size: 40,
                        ),
                        title: Text(
                          uname,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          statusText,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        trailing: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            if (widget.roomId != null) {
                              SocketService.inviteToSeat(
                                roomId: widget.roomId!,
                                seatIndex: seatIndex,
                                targetUserId: uid,
                              );
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Invited $uname to Seat ${seatIndex + 1}',
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          child: const Text('Invite'),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showSeatInviteDialog(int seatIndex, String fromUsername) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Seat Invitation',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          '$fromUsername invited you to Seat ${seatIndex + 1}. Join now?',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Decline'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (widget.roomId != null) {
                SocketService.updateRoomSeat(widget.roomId!, seatIndex, 'take');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }

  void _toggleSeat(int index) {
    final myId = ApiClient.currentUser?.id ?? 'me';
    final myName = ApiClient.currentUser?.displayName ?? 'You';
    final myInitials = ApiClient.currentUser?.initials ?? 'YO';

    // Owner cannot leave or move from the locked top Owner seat
    if (myId == _ownerSeat.userId || widget.userRole == 'owner') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Room Owner stays on the top Owner seat!')),
      );
      return;
    }

    if (widget.roomId != null) {
      SocketService.updateRoomSeat(widget.roomId!, index, 'take');
    } else {
      setState(() {
        for (var i = 0; i < _seats.length; i++) {
          if (_seats[i]?.userId == myId) _seats[i] = null;
        }
        _seats[index] = _SpeakerSeat(
          userId: myId,
          name: myName,
          initials: myInitials,
          avatarUrl: ApiClient.currentUser?.avatarUrl,
          role: 'Speaker',
          isSpeaking: _isMicOn,
          isMuted: !_isMicOn,
        );
      });
    }
  }

  void _toggleSpeaker() {
    final next = !_isSpeakerOn;
    setState(() => _isSpeakerOn = next);
    ActiveRoomManager.instance.isSpeakerOn = next;
    _applySpeakerState(next);
  }

  void _minimizeRoom() {
    if (_isExiting) return;
    ActiveRoomManager.instance.updateSession(_buildSessionSnapshot());
    ActiveRoomManager.instance.minimize();
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _exitRoom() async {
    if (_isExiting) return;
    _isExiting = true;
    await ActiveRoomManager.instance.exitActiveRoom();
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _showRoomInfoSheet() {
    final onlineCount = _roomMembers.isNotEmpty
        ? _roomMembers.length
        : 1 + _seats.where((s) => s != null).length;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final coverDisplay = _coverUrl.isNotEmpty
                ? _coverUrl
                : (_ownerSeat.avatarUrl ?? '');
            final resolvedCover = ApiClient.resolveImageUrl(coverDisplay);

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top-Right Settings (Owner or Admin) & Share Buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (_canManageRoom) ...[
                            _CircleSheetAction(
                              icon: Icons.settings_outlined,
                              onTap: () {
                                Navigator.pop(sheetContext);
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => RoomSettingsScreen(
                                      roomId: widget.roomId,
                                      isAdvance: widget.isAdvance,
                                      initialTitle: _roomTitle,
                                      initialCoverUrl: _coverUrl,
                                      initialBackgroundKey: _backgroundKey,
                                      initialAnnouncement: _announcement,
                                      initialCategory: _category,
                                      initialBanTextChat: _banTextChat,
                                      initialIsPrivate: _isPrivate,
                                      onSettingsChanged: ({
                                        required title,
                                        required coverUrl,
                                        required backgroundKey,
                                        required announcement,
                                        required category,
                                        required banTextChat,
                                        required isPrivate,
                                      }) {
                                        if (!mounted) return;
                                        setState(() {
                                          _roomTitle = title;
                                          _coverUrl = coverUrl;
                                          _backgroundKey = backgroundKey;
                                          _announcement = announcement;
                                          _category = category;
                                          _banTextChat = banTextChat;
                                          _isPrivate = isPrivate;
                                        });
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                          ],
                          _CircleSheetAction(
                            icon: Icons.ios_share_rounded,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Share Room coming soon!'),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Room Title + Exp Today (for Advance Room)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              _roomTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (widget.isAdvance)
                            GestureDetector(
                              onTap: _canManageRoom
                                  ? () {
                                      Navigator.pop(sheetCtx);
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => AdvanceRoomLevelScreen(
                                            roomTitle: _roomTitle,
                                            expToday: _expToday,
                                            totalExp: _totalExp,
                                          ),
                                        ),
                                      );
                                    }
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(
                                      'assets/badges/level_$_roomLevel.png',
                                      width: 28,
                                      height: 22,
                                      fit: BoxFit.contain,
                                    ),
                                    const SizedBox(width: 6),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        const Text(
                                          'Exp Today',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          '$_expToday',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (_canManageRoom) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Category Pill + Advanced Room + 7-Digit Room ID + Copy Icon
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _category,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (widget.isAdvance) ...[
                            const SizedBox(width: 8),
                            const Text(
                              'Advanced Room',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning,
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          Text(
                            'ID: ${_formatRoomId()}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: _formatRoomId()),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Room ID copied!'),
                                ),
                              );
                            },
                            child: const Icon(
                              Icons.copy_rounded,
                              size: 15,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Owner & Admins Horizontal Row
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _RoleUserCard(
                              initials: _ownerSeat.initials,
                              avatarUrl: _ownerSeat.avatarUrl,
                              name: _ownerSeat.name,
                              badgeLabel: 'Owner',
                              badgeColor: AppColors.warning,
                              icon: Icons.person_rounded,
                            ),
                            ..._admins.map((admin) {
                              final name = admin['displayName'] as String? ??
                                  'Admin';
                              final initials = name.length >= 2
                                  ? name.substring(0, 2).toUpperCase()
                                  : 'AD';
                              return Padding(
                                padding: const EdgeInsets.only(left: 14),
                                child: _RoleUserCard(
                                  initials: initials,
                                  avatarUrl: admin['avatarUrl'] as String?,
                                  name: name,
                                  badgeLabel: 'Admin',
                                  badgeColor: AppColors.primary,
                                  icon: Icons.shield_outlined,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Online & Members Cards
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.success.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      AppColors.success.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Online',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.success,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$onlineCount',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.success,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.success,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (widget.isAdvance) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.warning.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.warning
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Members',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '$_membersCount',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.warning,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      if (widget.isAdvance) ...[
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Followers',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              '$_followersCount',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Region',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              widget.region,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Follow / + Join OR Full-width Joined button (hidden for Owner)
                        if (!_isOwner && _isMember)
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: OutlinedButton(
                              onPressed: () {
                                showDialog<void>(
                                  context: context,
                                  builder: (dialogCtx) => AlertDialog(
                                    backgroundColor: AppColors.surface,
                                    actionsAlignment: MainAxisAlignment.center,
                                    content: const Text(
                                      'Confirm to unfollow room?',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogCtx),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () async {
                                          Navigator.pop(dialogCtx);
                                          if (widget.roomId == null) return;
                                          try {
                                            final res = await ApiClient
                                                .leaveRoomMembership(
                                              widget.roomId!,
                                            );
                                            if (!mounted) return;
                                            setState(() {
                                              _isMember = false;
                                              _isFollowing = false;
                                              _membersCount =
                                                  (res['membersCount'] as num?)
                                                          ?.toInt() ??
                                                      _membersCount;
                                              _followersCount =
                                                  (res['followersCount']
                                                              as num?)
                                                          ?.toInt() ??
                                                      _followersCount;
                                            });
                                            setSheetState(() {});
                                          } catch (_) {}
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Confirm'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                side: const BorderSide(color: AppColors.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: const Text(
                                'Joined',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                        else if (!_isOwner)
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      if (widget.roomId == null) return;
                                      try {
                                        final res =
                                            await ApiClient.toggleFollowRoom(
                                          widget.roomId!,
                                        );
                                        if (!mounted) return;
                                        setState(() {
                                          _isFollowing =
                                              res['isFollowing'] == true;
                                          _followersCount =
                                              (res['followersCount'] as num?)
                                                      ?.toInt() ??
                                                  _followersCount;
                                        });
                                        setSheetState(() {});
                                      } catch (_) {}
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _isFollowing
                                          ? Colors.white
                                          : AppColors.primary,
                                      backgroundColor: _isFollowing
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      side: const BorderSide(
                                        color: AppColors.primary,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    icon: Icon(
                                      _isFollowing
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      _isFollowing ? 'Following' : 'Follow',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: SizedBox(
                                  height: 46,
                                  child: ElevatedButton.icon(
                                    onPressed: () async {
                                      if (widget.roomId == null) return;
                                      try {
                                        final res =
                                            await ApiClient.joinRoomAsMember(
                                          widget.roomId!,
                                        );
                                        if (!mounted) return;
                                        setState(() {
                                          _isMember = true;
                                          _membersCount =
                                              (res['membersCount'] as num?)
                                                      ?.toInt() ??
                                                  _membersCount;
                                        });
                                        setSheetState(() {});
                                      } catch (_) {}
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text(
                                      'Join',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ] else ...[
                        const SizedBox(height: 20),
                        const Text(
                          'Announcement',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _announcement.isEmpty
                              ? 'No announcement yet.'
                              : _announcement,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Overlapping Rounded-Square Room Cover/PFP
                Positioned(
                  top: -36,
                  left: 20,
                  child: Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.primary, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.45),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: resolvedCover.isNotEmpty
                          ? Image.network(
                              resolvedCover,
                              width: 78,
                              height: 78,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  _ownerSeat.initials,
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                _ownerSeat.initials,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openRoomSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoomSettingsScreen(
          roomId: widget.roomId,
          isAdvance: widget.isAdvance,
          initialTitle: _roomTitle,
          initialCoverUrl: _coverUrl,
          initialBackgroundKey: _backgroundKey,
          initialAnnouncement: _announcement,
          initialCategory: _category,
          initialBanTextChat: _banTextChat,
          initialIsPrivate: _isPrivate,
          onSettingsChanged: ({
            required title,
            required coverUrl,
            required backgroundKey,
            required announcement,
            required category,
            required banTextChat,
            required isPrivate,
          }) {
            if (!mounted) return;
            setState(() {
              _roomTitle = title;
              _coverUrl = coverUrl;
              _backgroundKey = backgroundKey;
              _announcement = announcement;
              _category = category;
              _banTextChat = banTextChat;
              _isPrivate = isPrivate;
            });
          },
        ),
      ),
    );
  }

  void _confirmExitFromMenu() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsAlignment: MainAxisAlignment.center,
        content: const Text(
          'Confirm to exit?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _exitRoom();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeRoomMode(
    String mode, {
    String? newCategory,
    bool standUpAllSeats = false,
  }) async {
    if (!_canManageRoom) return;
    if (standUpAllSeats) {
      for (var i = 0; i < _seats.length; i++) {
        final s = _seats[i];
        if (s != null && widget.roomId != null) {
          SocketService.updateRoomSeat(
            widget.roomId!,
            i,
            'leave',
            targetUserId: s.userId,
          );
        }
        _seats[i] = null;
      }
    }
    setState(() {
      _roomMode = mode;
      if (newCategory != null) _category = newCategory;
      if (mode == 'normal') _videoId = '';
      _messages.add(('system', 'Owner changed the mode'));
    });
    if (widget.roomId != null) {
      try {
        await ApiClient.updateVoiceRoomSettings(
          roomId: widget.roomId!,
          roomMode: mode,
          category: newCategory,
          videoId: mode == 'normal' ? '' : null,
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _confirmSwitchToNormal(String chosenTag) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        actionsAlignment: MainAxisAlignment.center,
        content: const Text(
          'By switching the mode all the players using the mic will stand up. Switch anyway?',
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
    if (confirmed == true) {
      await _changeRoomMode(
        'normal',
        newCategory: chosenTag,
        standUpAllSeats: true,
      );
    }
  }

  Future<void> _promptAddVideo() async {
    if (!_canManageRoom) return;
    final ctrl = TextEditingController();
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text(
          'Add YouTube Video',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Paste YouTube link or Video ID',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Quick Picks:',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Lofi Beats'),
                  onPressed: () => Navigator.pop(dialogCtx, 'jfKfPfyJRdk'),
                ),
                ActionChip(
                  label: const Text('Chill Vibes'),
                  onPressed: () => Navigator.pop(dialogCtx, '5qap5aO4i9A'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_videoId.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, ''),
              child: const Text('Remove'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final id = extractYouTubeVideoId(ctrl.text);
              if (id == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid YouTube link or ID'),
                  ),
                );
                return;
              }
              Navigator.pop(dialogCtx, id);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
            ),
            child: const Text('Play'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _videoId = picked);
    if (widget.roomId != null) {
      try {
        await ApiClient.updateVoiceRoomSettings(
          roomId: widget.roomId!,
          videoId: picked,
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _changeTagFromMenu(String tag) async {
    if (!_canManageRoom) return;
    setState(() {
      _category = tag;
      _messages.add(('system', 'Owner changed the tag'));
    });
    if (widget.roomId != null) {
      try {
        await ApiClient.updateVoiceRoomSettings(
          roomId: widget.roomId!,
          category: tag,
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _showInviteFriendsSheet() async {
    final invitedIds = <String>{};
    List<Map<String, dynamic>>? friends;
    String? errorMsg;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF131424),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (friends == null && errorMsg == null) {
            ApiClient.getFriends().then((list) {
              if (!ctx.mounted) return;
              final mutual = list
                  .where((f) => f['friendshipStatus'] == 'accepted')
                  .toList();
              setSheetState(() => friends = mutual);
            }).catchError((e) {
              if (!ctx.mounted) return;
              setSheetState(
                () => errorMsg = e.toString().replaceFirst('Exception: ', ''),
              );
            });
          }

          String initialsOf(String name) {
            final c = name.trim();
            if (c.length >= 2) return c.substring(0, 2).toUpperCase();
            return c.isEmpty ? 'PZ' : c.toUpperCase();
          }

          void sendRoomInvite(Map<String, dynamic> friend) {
            final friendId = friend['id']?.toString() ?? '';
            if (friendId.isEmpty || invitedIds.contains(friendId)) return;

            final code =
                (widget.roomCode != null && widget.roomCode!.isNotEmpty)
                    ? widget.roomCode!
                    : (widget.roomId ?? '');
            final payload = jsonEncode({
              'roomId': widget.roomId ?? '',
              'roomCode': code,
              'roomTitle': _roomTitle,
              'roomTag': _category,
              'coverUrl': _coverUrl,
              'isAdvance': widget.isAdvance,
              'isPrivate': _isPrivate,
            });

            SocketService.sendMessage(
              receiverId: friendId,
              content: '__ROOM_INVITE__:$payload',
            );
            setSheetState(() => invitedIds.add(friendId));
          }

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.58,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_add_alt_1_rounded,
                          color: Color(0xFF38BDF8),
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Invite Friends',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white12),
                  Expanded(
                    child: errorMsg != null
                        ? Center(
                            child: Text(
                              errorMsg!,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          )
                        : friends == null
                            ? const Center(child: CircularProgressIndicator())
                            : friends!.isEmpty
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text(
                                        'No mutual friends added yet.',
                                        style: TextStyle(color: Colors.white60),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    itemCount: friends!.length,
                                    separatorBuilder: (_, _) => const Divider(
                                      height: 1,
                                      color: Colors.white10,
                                    ),
                                    itemBuilder: (_, i) {
                                      final f = friends![i];
                                      final fid = f['id']?.toString() ?? '';
                                      final name =
                                          f['displayName'] as String? ??
                                              'Friend';
                                      final avatarUrl =
                                          f['avatarUrl'] as String?;
                                      final invited = invitedIds.contains(fid);

                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        child: Row(
                                          children: [
                                            PZAvatar(
                                              initials: initialsOf(name),
                                              avatarUrl: avatarUrl,
                                              size: 44,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                name,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            ElevatedButton(
                                              onPressed: invited
                                                  ? null
                                                  : () => sendRoomInvite(f),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: invited
                                                    ? Colors.white12
                                                    : const Color(0xFF38BDF8),
                                                foregroundColor: invited
                                                    ? Colors.white60
                                                    : const Color(0xFF0F172A),
                                                disabledBackgroundColor:
                                                    Colors.white12,
                                                disabledForegroundColor:
                                                    Colors.white60,
                                                elevation: 0,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 8,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                ),
                                              ),
                                              child: Text(
                                                invited ? 'Invited' : 'Invite',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showRoomMenu() {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Room Menu',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogCtx, _, _) {
        const tags = ['Friends', 'Music', 'Game', 'Chats'];
        var showTags = _roomMode != 'video';
        var pendingNormalSwitch = false;
        return StatefulBuilder(
          builder: (context, setMenuState) {
            return Align(
              alignment: Alignment.topCenter,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xEE111216),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(22),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Room mode',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _TopMenuModeTile(
                                icon: Icons.home_rounded,
                                label: 'Normal',
                                iconColor: const Color(0xFF38BDF8),
                                selected:
                                    _roomMode == 'normal' || pendingNormalSwitch,
                                onTap: () {
                                  if (_roomMode == 'video') {
                                    setMenuState(() {
                                      pendingNormalSwitch = true;
                                      showTags = true;
                                    });
                                    return;
                                  }
                                  Navigator.pop(dialogCtx);
                                },
                              ),
                              _TopMenuModeTile(
                                icon: Icons.gavel_rounded,
                                label: 'Auction',
                                iconColor: const Color(0xFFA855F7),
                                selected: false,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Auction mode coming soon!'),
                                    ),
                                  );
                                },
                              ),
                              _TopMenuModeTile(
                                icon: Icons.live_tv_rounded,
                                label: 'Video',
                                iconColor: const Color(0xFFF87171),
                                selected:
                                    _roomMode == 'video' && !pendingNormalSwitch,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  if (_roomMode != 'video') {
                                    _changeRoomMode('video');
                                  }
                                },
                              ),
                              _TopMenuModeTile(
                                icon: Icons.sports_esports_rounded,
                                label: 'Games',
                                iconColor: const Color(0xFF34D399),
                                selected: false,
                                onTap: () {
                                  Navigator.pop(dialogCtx);
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Games mode coming soon!'),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          if (showTags) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: tags.map((tag) {
                                  final isSelected = _category == tag;
                                  return Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        if (!_canManageRoom) return;
                                        if (pendingNormalSwitch) {
                                          Navigator.pop(dialogCtx);
                                          _confirmSwitchToNormal(tag);
                                          return;
                                        }
                                        setMenuState(() {});
                                        _changeTagFromMenu(tag);
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFF38BDF8)
                                                  .withValues(alpha: 0.14)
                                              : Colors.white
                                                  .withValues(alpha: 0.04),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected
                                                ? const Color(0xFF38BDF8)
                                                : Colors.white
                                                    .withValues(alpha: 0.14),
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            tag,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: isSelected
                                                  ? const Color(0xFF38BDF8)
                                                  : Colors.white70,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          const Text(
                            'Room function',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _TopMenuFunctionItem(
                                  icon: Icons.person_add_outlined,
                                  label: 'Invite Friends',
                                  onTap: () {
                                    Navigator.pop(dialogCtx);
                                    _showInviteFriendsSheet();
                                  },
                                ),
                              ),
                              Expanded(
                                child: _TopMenuFunctionItem(
                                  icon: Icons.music_note_outlined,
                                  label: 'Gift Sounds',
                                  onTap: () {
                                    Navigator.pop(dialogCtx);
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text('Gift Sounds coming soon!'),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Expanded(
                                child: _TopMenuFunctionItem(
                                  icon: Icons.report_gmailerrorred_outlined,
                                  label: 'Report Room',
                                  onTap: () {
                                    Navigator.pop(dialogCtx);
                                    ScaffoldMessenger.of(this.context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text('Report Room coming soon!'),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Expanded(
                                child: _TopMenuFunctionItem(
                                  icon: Icons.exit_to_app_rounded,
                                  label: 'Exit',
                                  onTap: () {
                                    Navigator.pop(dialogCtx);
                                    _confirmExitFromMenu();
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (_canManageRoom) ...[
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _TopMenuFunctionItem(
                                    icon: Icons.settings_outlined,
                                    label: 'Settings',
                                    onTap: () {
                                      Navigator.pop(dialogCtx);
                                      _openRoomSettings();
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _TopMenuFunctionItem(
                                    icon: Icons.present_to_all_rounded,
                                    label: 'Recommendation\nCard',
                                    onTap: () {
                                      Navigator.pop(dialogCtx);
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Recommendation Card coming soon!',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _TopMenuFunctionItem(
                                    icon: Icons.flag_outlined,
                                    label: 'Rally Fans',
                                    onTap: () {
                                      Navigator.pop(dialogCtx);
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('Rally Fans coming soon!'),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const Expanded(child: SizedBox.shrink()),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      transitionBuilder: (_, anim, _, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        );
      },
    );
  }

  String _formatRoomId() {
    if (widget.roomCode != null && widget.roomCode!.isNotEmpty) {
      return widget.roomCode!;
    }
    final raw = widget.roomId ?? '1174354';
    return raw.length > 7 ? raw.substring(0, 7) : raw;
  }

  @override
  Widget build(BuildContext context) {
    final occupiedCount = 1 + _seats.where((s) => s != null).length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _minimizeRoom();
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_backgroundKey == 'night_penthouse') ...[
            Image.asset(
              'assets/rooms/bg_night_penthouse.jpg',
              fit: BoxFit.cover,
            ),
            Container(
              color: Colors.black.withValues(alpha: 0.25),
            ),
          ],
          SafeArea(
            child: Stack(
          children: [
            Column(
              children: [
                // Top Header: Room Title / Tag / ID Pill + Count + More
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
                  child: Row(
                    children: [
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 225,
                            maxWidth: 280,
                          ),
                          child: GestureDetector(
                          onTap: (_isOwner || widget.isAdvance)
                              ? _showRoomInfoSheet
                              : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppColors.border.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.isAdvance) ...[
                                      Image.asset(
                                        'assets/badges/level_$_roomLevel.png',
                                        width: 22,
                                        height: 18,
                                        fit: BoxFit.contain,
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    Flexible(
                                      child: Text(
                                        _roomTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                    if (_isPrivate) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.lock_rounded,
                                        size: 11,
                                        color: AppColors.warning,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _roomMode == 'video' ? 'Video' : _category,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                        height: 1.1,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'ID: ${_formatRoomId()}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        color: AppColors.textSecondary,
                                        height: 1.1,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Text(
                          '${_roomMembers.isNotEmpty ? _roomMembers.length : 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: _showRoomMenu,
                        icon: const Icon(
                          Icons.more_horiz_rounded,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                if (_roomMode == 'video') ...[
                  // Video Room YouTube Box
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                    child: Container(
                      height: 184,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D13),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _videoId.isNotEmpty
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                PZYouTubePlayer(
                                  videoId: _videoId,
                                  canControl: _isOwner,
                                ),
                                if (_canManageRoom)
                                  Positioned(
                                    right: 8,
                                    top: 8,
                                    child: GestureDetector(
                                      onTap: _promptAddVideo,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: const Text(
                                          'Change',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : Stack(
                              children: [
                                Positioned(
                                  left: 12,
                                  top: 10,
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF0000),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'YouTube',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Choose a YouTube video to watch\nand chat with friends in the whole room',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: Colors.white70,
                                        ),
                                      ),
                                      if (_canManageRoom) ...[
                                        const SizedBox(height: 14),
                                        GestureDetector(
                                          onTap: _promptAddVideo,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 22,
                                              vertical: 9,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1F2937),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: const Color(0xFF38BDF8)
                                                    .withValues(alpha: 0.4),
                                              ),
                                            ),
                                            child: const Text(
                                              'Add video',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF38BDF8),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  // 12 Compact Seats (2 Rows x 6 Columns: Owner + 11 Guest Seats)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 12,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 6,
                        childAspectRatio: 0.78,
                      ),
                      itemBuilder: (context, gridIdx) {
                        if (gridIdx == 0) {
                          return GestureDetector(
                            onTap: () => showUserMiniProfilePopup(
                              context,
                              userId: _ownerSeat.userId,
                              displayName: _ownerSeat.name,
                              initials: _ownerSeat.initials,
                              avatarUrl: _ownerSeat.avatarUrl,
                              roomId: widget.roomId,
                              onGiftSent: _triggerGiftOverlay,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildOwnerAvatar(size: 44),
                                const SizedBox(height: 3),
                                Text(
                                  _ownerSeat.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        final seatIndex = gridIdx - 1;
                        final seat = _seats[seatIndex];
                        if (seat == null) {
                          final isClosed = _seatClosed[seatIndex];
                          final isMuted = _seatMuted[seatIndex];
                          return GestureDetector(
                            onTap: () => _onEmptySeatTap(seatIndex),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isClosed
                                            ? AppColors.surfaceElevated
                                            : AppColors.surface,
                                        border: Border.all(
                                          color: isClosed
                                              ? AppColors.border
                                              : AppColors.warning.withValues(
                                                  alpha: 0.55,
                                                ),
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Icon(
                                        isClosed
                                            ? Icons.lock_outline_rounded
                                            : Icons.add_rounded,
                                        size: 18,
                                        color: isClosed
                                            ? AppColors.textMuted
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                    if (isMuted)
                                      Positioned(
                                        right: -2,
                                        bottom: -2,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: AppColors.error,
                                          ),
                                          child: const Icon(
                                            Icons.mic_off_rounded,
                                            size: 9,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }
                        return GestureDetector(
                          onTap: () => showUserMiniProfilePopup(
                            context,
                            userId: seat.userId,
                            displayName: seat.name,
                            initials: seat.initials,
                            avatarUrl: seat.avatarUrl,
                            roomId: widget.roomId,
                            onModerateTap: () =>
                                _showModerationSheet(seatIndex, seat),
                            onGiftSent: _triggerGiftOverlay,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  PZAvatar(
                                    initials: seat.initials,
                                    avatarUrl: seat.avatarUrl,
                                    size: 44,
                                    isSpeaking: seat.isSpeaking && !seat.isMuted,
                                  ),
                                  if (seat.isMuted)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.error,
                                        ),
                                        child: const Icon(
                                          Icons.mic_off_rounded,
                                          size: 9,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                seat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ] else ...[
                Stack(
                  children: [
                    IgnorePointer(
                      ignoring: _isRoomMicsLockedByAbsence,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                // Locked Top Owner Seat
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 18),
                  child: GestureDetector(
                    onTap: () => showUserMiniProfilePopup(
                      context,
                      userId: _ownerSeat.userId,
                      displayName: _ownerSeat.name,
                      initials: _ownerSeat.initials,
                      avatarUrl: _ownerSeat.avatarUrl,
                      roomId: widget.roomId,
                      onGiftSent: _triggerGiftOverlay,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildOwnerAvatar(size: 64),
                        const SizedBox(height: 8),
                        Text(
                          _ownerSeat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 8 Guest Seats (2 Rows x 4 Columns)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 8,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.85,
                    ),
                    itemBuilder: (context, index) {
                      final seat = _seats[index];
                      if (seat == null) {
                        final isClosed = _seatClosed[index];
                        final isMuted = _seatMuted[index];
                        return GestureDetector(
                          onTap: () => _onEmptySeatTap(index),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isClosed
                                          ? AppColors.surfaceElevated
                                          : AppColors.surface,
                                      border: Border.all(
                                        color: isClosed
                                            ? AppColors.border
                                            : AppColors.warning.withValues(
                                                alpha: 0.55,
                                              ),
                                        width: 1.3,
                                      ),
                                    ),
                                    child: Icon(
                                      isClosed
                                          ? Icons.lock_outline_rounded
                                          : Icons.add_rounded,
                                      size: 22,
                                      color: isClosed
                                          ? AppColors.textMuted
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                  if (isMuted)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: AppColors.error,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.mic_off_rounded,
                                          size: 11,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 22),
                            ],
                          ),
                        );
                      }

                      return GestureDetector(
                        onTap: () => showUserMiniProfilePopup(
                          context,
                          userId: seat.userId,
                          displayName: seat.name,
                          initials: seat.initials,
                          avatarUrl: seat.avatarUrl,
                          roomId: widget.roomId,
                          onModerateTap: () =>
                              _showModerationSheet(index, seat),
                          onGiftSent: _triggerGiftOverlay,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                PZAvatar(
                                  initials: seat.initials,
                                  avatarUrl: seat.avatarUrl,
                                  size: 58,
                                  isSpeaking: !seat.isMuted &&
                                      (seat.userId == ApiClient.currentUser?.id
                                          ? _isMicOn
                                          : seat.isSpeaking),
                                ),
                                if (seat.isMuted)
                                  Positioned(
                                    right: -2,
                                    bottom: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: AppColors.error,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.mic_off_rounded,
                                        size: 11,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              seat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                        ],
                      ),
                    ),
                    if (_isRoomMicsLockedByAbsence)
                      Positioned.fill(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'The room owner and admin / Co-owner have exited from the room. Mics are temporarily unavailable.\nHere are some recommended rooms',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.45,
                                ),
                              ),
                              if (_recommendedRooms.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: _recommendedRooms.map((r) {
                                    final title =
                                        r['title'] as String? ?? 'Voice Room';
                                    final hostName =
                                        r['hostName'] as String? ?? 'Host';
                                    final avatarUrl =
                                        r['hostAvatarUrl'] as String?;
                                    final initials = hostName.length >= 2
                                        ? hostName
                                            .substring(0, 2)
                                            .toUpperCase()
                                        : 'PZ';
                                    final cat =
                                        r['category'] as String? ?? 'Live';
                                    return Expanded(
                                      child: GestureDetector(
                                        onTap: () => _joinRecommendedRoom(r),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: Colors.white70,
                                                  width: 1.5,
                                                ),
                                              ),
                                              child: PZAvatar(
                                                initials: initials,
                                                avatarUrl: avatarUrl,
                                                size: 56,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                              ),
                                              child: Text(
                                                title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              cat,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 10.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                ],

                const SizedBox(height: 12),

                // Room Text Chat
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: _messages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final (sender, msg) = _messages[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '$sender: ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                  fontSize: 13,
                                ),
                              ),
                              TextSpan(
                                text: msg,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Bottom Bar: Speaker | Mic | Type... | Emoji | Gift | Task Box | Grid
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      _BottomIconButton(
                        icon: _isSpeakerOn
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: _isSpeakerOn
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        onTap: _toggleSpeaker,
                      ),
                      if (_isSeated) ...[
                        const SizedBox(width: 6),
                        _BottomIconButton(
                          icon: _isMicOn
                              ? Icons.mic_rounded
                              : Icons.mic_off_rounded,
                          color: _isMicOn
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          onTap: _toggleMic,
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 38,
                          child: TextField(
                            controller: _chatController,
                            enabled: !(_banTextChat && !_isOwner),
                            onSubmitted: (_) => _sendMessage(),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              hintText: (_banTextChat && !_isOwner)
                                  ? 'Chat muted by owner'
                                  : 'Type...',
                              hintStyle: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                              filled: true,
                              fillColor: AppColors.surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _BottomIconButton(
                        icon: Icons.sentiment_satisfied_alt_rounded,
                        color: AppColors.textSecondary,
                        onTap: () {
                          _chatController.text = '${_chatController.text}😊';
                        },
                      ),
                      const SizedBox(width: 6),
                      _BottomIconButton(
                        icon: Icons.card_giftcard_rounded,
                        color: AppColors.warning,
                        onTap: () {
                          final myId = ApiClient.currentUser?.id;
                          final seatedList = <GiftRecipient>[];
                          final seenIds = <String>{};

                          void addSeat(_SpeakerSeat? seat, String label) {
                            if (seat == null || seat.userId.isEmpty) return;
                            if (!seenIds.add(seat.userId)) return;
                            seatedList.add(
                              GiftRecipient(
                                userId: seat.userId,
                                name: seat.name,
                                initials: seat.initials,
                                avatarUrl: seat.avatarUrl,
                                seatLabel: label,
                              ),
                            );
                          }

                          addSeat(_ownerSeat, '★');
                          for (var i = 0; i < _seats.length; i++) {
                            addSeat(_seats[i], '${i + 1}');
                          }

                          final target = _seats.firstWhere(
                                (s) => s != null && s.userId != myId,
                                orElse: () => _ownerSeat,
                              ) ??
                              _ownerSeat;
                          showGiftPickerSheet(
                            context,
                            receiverId: target.userId,
                            receiverName: target.name,
                            seatedUsers: seatedList,
                            roomId: widget.roomId,
                            onGiftSent: _triggerGiftOverlay,
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      _BottomIconButton(
                        icon: Icons.inventory_2_outlined,
                        color: AppColors.textSecondary,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Room Tasks coming soon!'),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      _BottomIconButton(
                        icon: Icons.grid_view_rounded,
                        color: AppColors.textSecondary,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Room Tools coming soon!'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_activeGiftAnim != null)
              Positioned.fill(
                child: PZGiftOverlay(giftData: _activeGiftAnim!),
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

class _RoleUserCard extends StatelessWidget {
  const _RoleUserCard({
    required this.initials,
    this.avatarUrl,
    required this.name,
    required this.badgeLabel,
    required this.badgeColor,
    required this.icon,
  });

  final String initials;
  final String? avatarUrl;
  final String name;
  final String badgeLabel;
  final Color badgeColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        PZAvatar(
          initials: initials,
          avatarUrl: avatarUrl,
          size: 56,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 78,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 11, color: badgeColor),
              const SizedBox(width: 3),
              Text(
                badgeLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CircleSheetAction extends StatelessWidget {
  const _CircleSheetAction({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surfaceElevated,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, size: 19, color: AppColors.textPrimary),
      ),
    );
  }
}

class _BottomIconButton extends StatelessWidget {
  const _BottomIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surfaceElevated,
        ),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }
}

class _ModActionTile extends StatelessWidget {
  const _ModActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.textPrimary,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
      onTap: onTap,
    );
  }
}

class _SpeakerSeat {
  const _SpeakerSeat({
    required this.userId,
    required this.name,
    required this.initials,
    this.avatarUrl,
    required this.role,
    required this.isSpeaking,
    required this.isMuted,
  });

  final String userId;
  final String name;
  final String initials;
  final String? avatarUrl;
  final String role;
  final bool isSpeaking;
  final bool isMuted;

  _SpeakerSeat copyWith({
    String? role,
    bool? isSpeaking,
    bool? isMuted,
  }) {
    return _SpeakerSeat(
      userId: userId,
      name: name,
      initials: initials,
      avatarUrl: avatarUrl,
      role: role ?? this.role,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      isMuted: isMuted ?? this.isMuted,
    );
  }
}

class _TopMenuModeTile extends StatelessWidget {
  const _TopMenuModeTile({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color iconColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: iconColor),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopMenuFunctionItem extends StatelessWidget {
  const _TopMenuFunctionItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: Colors.white),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.25,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }
}
