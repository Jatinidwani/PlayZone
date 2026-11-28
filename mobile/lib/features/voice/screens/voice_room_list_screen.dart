import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/active_room_manager.dart';
import '../../../core/services/api_client.dart';
import '../../../core/services/socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pz_avatar.dart';
import '../../../core/widgets/pz_primary_button.dart';
import '../../../core/widgets/pz_text_field.dart';
import 'create_voice_room_screen.dart';
import 'subscribe_advance_room_screen.dart';
import 'voice_room_screen.dart';

/// Voice Room List screen connected to PostgreSQL + LiveKit backend.
class VoiceRoomListScreen extends StatefulWidget {
  const VoiceRoomListScreen({super.key});

  @override
  State<VoiceRoomListScreen> createState() => _VoiceRoomListScreenState();
}

class _VoiceRoomListScreenState extends State<VoiceRoomListScreen> {
  final PageController _bannerController = PageController();
  final PageController _categoryPageController = PageController();
  final TextEditingController _roomUidController = TextEditingController();
  int _bannerIndex = 0;
  String _selectedCategory = 'All';
  bool _isLoading = false;
  bool _showRoomSearch = false;
  List<_VoiceRoomItem> _rooms = [];
  Map<String, dynamic>? _myAdvanceRoom;
  StreamSubscription<Map<String, dynamic>>? _roomsSub;
  Timer? _roomsSyncTimer;

  static const _categories = [
    'All',
    'Recents',
    'Friends',
    'PK',
    'Music',
    'Video',
    'Games',
    'Chats',
  ];

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  static const _banners = [
    (
      'Voice Rooms',
      'Make New Friends',
      'Chat • Play • Enjoy Together',
      Icons.mic_rounded,
    ),
    (
      'Squad Hangout',
      'Ludo & Jackaroo',
      'Talk live while playing games',
      Icons.headset_mic_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadRooms();
    _roomsSub = SocketService.onRoomsUpdated.listen((_) {
      _loadRooms(silent: true);
    });
    _roomsSyncTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _loadRooms(silent: true),
    );
  }

  @override
  void dispose() {
    _roomsSyncTimer?.cancel();
    _roomsSub?.cancel();
    _bannerController.dispose();
    _categoryPageController.dispose();
    _roomUidController.dispose();
    super.dispose();
  }

  Future<void> _loadRooms({bool silent = false}) async {
    if (ApiClient.currentUser == null) return;
    if (!silent) setState(() => _isLoading = true);
    try {
      final list = await ApiClient.getVoiceRooms(category: 'All');
      final adv = await ApiClient.getMyAdvanceRoom();
      if (!mounted) return;
      setState(() {
        _myAdvanceRoom = adv;
        _rooms = list.map((r) {
          final host = r['hostName'] as String? ?? 'Host';
          final initials =
              host.length >= 2 ? host.substring(0, 2).toUpperCase() : 'HZ';
          return _VoiceRoomItem(
            id: r['id'] as String,
            roomCode: r['roomCode'] as String?,
            title: r['title'] as String? ?? 'Voice Room',
            hostId: r['hostId'] as String? ?? '',
            host: host,
            hostInitials: initials,
            hostAvatarUrl: r['hostAvatarUrl'] as String?,
            category: r['category'] as String? ?? 'Gaming',
            tagLabel: r['category'] as String? ?? 'Gaming',
            roomMode: r['roomMode'] as String? ?? 'normal',
            isPrivate: r['isPrivate'] == true,
            isAdvance: r['isAdvance'] == true,
          );
        }).toList();
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<_VoiceRoomItem> _roomsForCategory(String cat) {
    if (cat == 'All' || cat == 'Recents') return _rooms;
    final lower = cat.toLowerCase();
    if (lower == 'games' || lower == 'game' || lower == 'gaming') {
      return _rooms.where((r) {
        final c = r.category.toLowerCase();
        return c == 'game' || c == 'games' || c == 'gaming';
      }).toList();
    }
    if (lower == 'video') {
      return _rooms
          .where((r) =>
              r.category.toLowerCase() == 'video' || r.roomMode == 'video')
          .toList();
    }
    return _rooms.where((r) => r.category.toLowerCase() == lower).toList();
  }

  Future<void> _joinByRoomCode() async {
    final code = _roomUidController.text.trim();
    if (!RegExp(r'^\d{7}$').hasMatch(code)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid 7-digit Room UID')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    if (!await ActiveRoomManager.instance.confirmSwitchRoomIfNeeded(context)) {
      return;
    }
    if (!mounted) return;
    try {
      Map<String, dynamic> joinData;
      try {
        joinData = await ApiClient.joinVoiceRoomByCode(code);
      } catch (e) {
        final msg = e.toString();
        if (!msg.contains('Invalid room PIN') || !mounted) rethrow;
        final pinCtrl = TextEditingController();
        final pin = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Private Room'),
            content: PZTextField(
              controller: pinCtrl,
              label: 'Room PIN',
              hint: 'Enter 4+ digit PIN',
              keyboardType: TextInputType.number,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, pinCtrl.text.trim()),
                child: const Text(
                  'Join',
                  style: TextStyle(color: AppColors.primary),
                ),
              ),
            ],
          ),
        );
        if (pin == null || pin.isEmpty) return;
        joinData = await ApiClient.joinVoiceRoomByCode(code, pin: pin);
      }

      if (!mounted) return;
      final roomMap = joinData['room'] as Map<String, dynamic>? ?? {};
      _roomUidController.clear();
      setState(() => _showRoomSearch = false);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceRoomScreen(
            roomId: roomMap['id'] as String?,
            roomCode: roomMap['roomCode'] as String? ?? code,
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
      _loadRooms();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openRoom(_VoiceRoomItem room) async {
    if (!await ActiveRoomManager.instance.confirmSwitchRoomIfNeeded(
      context,
      targetRoomId: room.id,
    )) {
      return;
    }
    if (!mounted) return;
    String? pin;
    final isHost =
        room.hostId.isNotEmpty && room.hostId == ApiClient.currentUser?.id;
    if (room.isPrivate && !isHost) {
      final pinController = TextEditingController();
      pin = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Private Room'),
            content: PZTextField(
              controller: pinController,
              label: 'Room PIN',
              hint: 'Enter 4-digit PIN',
              keyboardType: TextInputType.number,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, pinController.text.trim()),
                child: const Text(
                  'Join',
                  style: TextStyle(color: AppColors.primary),
                ),
              ),
            ],
          );
        },
      );
      if (pin == null) return;
    }

    try {
      final joinData = await ApiClient.joinVoiceRoom(room.id, pin: pin);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceRoomScreen(
            roomId: room.id,
            roomCode: room.roomCode ?? (joinData['room'] as Map?)?['roomCode'] as String?,
            roomTitle: (joinData['room'] as Map?)?['title'] as String? ?? room.title,
            category: (joinData['room'] as Map?)?['category'] as String? ?? room.category,
            isPrivate: (joinData['room'] as Map?)?['isPrivate'] == true || room.isPrivate,
            isAdvance: (joinData['room'] as Map?)?['isAdvance'] == true || room.isAdvance,
            coverUrl: (joinData['room'] as Map?)?['coverUrl'] as String? ?? '',
            backgroundKey:
                (joinData['room'] as Map?)?['backgroundKey'] as String? ??
                'brief',
            roomMode:
                (joinData['room'] as Map?)?['roomMode'] as String? ?? 'normal',
            videoId: (joinData['room'] as Map?)?['videoId'] as String? ?? '',
            region: (joinData['room'] as Map?)?['region'] as String? ?? 'India',
            expToday: ((joinData['room'] as Map?)?['expToday'] as num?)?.toInt() ?? 0,
            totalExp: ((joinData['room'] as Map?)?['totalExp'] as num?)?.toInt() ?? 0,
            membersCount: ((joinData['room'] as Map?)?['membersCount'] as num?)?.toInt() ?? 0,
            followersCount: ((joinData['room'] as Map?)?['followersCount'] as num?)?.toInt() ?? 0,
            isMember: (joinData['room'] as Map?)?['isMember'] == true,
            isFollowing: (joinData['room'] as Map?)?['isFollowing'] == true,
            admins: (((joinData['room'] as Map?)?['admins'] as List<dynamic>?) ??
                    const [])
                .cast<Map<String, dynamic>>(),
            announcement: (joinData['room'] as Map?)?['announcement'] as String? ??
                'Welcome to the room! Be respectful and have fun.',
            banTextChat: (joinData['room'] as Map?)?['banTextChat'] == true,
            hostId: room.hostId,
            hostName: room.host,
            hostAvatarUrl: room.hostAvatarUrl ??
                (joinData['room'] as Map?)?['hostAvatarUrl'] as String?,
            livekitUrl: joinData['livekitUrl'] as String?,
            livekitToken: joinData['token'] as String?,
            userRole: joinData['role'] as String? ?? 'member',
          ),
        ),
      );
      _loadRooms();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _showCreateRoomSheet() {
    final titleController = TextEditingController();
    final pinController = TextEditingController();
    String category = 'Gaming';
    bool isPrivate = false;
    bool isCreating = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create Voice Room',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PZTextField(
                    controller: titleController,
                    label: 'Room Title',
                    hint: 'e.g. Weekend Squad Hangout',
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: ['Gaming', 'Chill', 'Music', 'Friends'].map((cat) {
                      final selected = cat == category;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surfaceElevated,
                        onSelected: (_) => setSheetState(() => category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Private Room (PIN Required)',
                      style: TextStyle(fontSize: 14),
                    ),
                    value: isPrivate,
                    activeThumbColor: AppColors.primary,
                    onChanged: (val) => setSheetState(() => isPrivate = val),
                  ),
                  if (isPrivate) ...[
                    PZTextField(
                      controller: pinController,
                      label: '4-Digit PIN',
                      hint: '1234',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 14),
                  ],
                  const SizedBox(height: 8),
                  PZPrimaryButton(
                    label: 'Start Room',
                    isLoading: isCreating,
                    onPressed: () async {
                      final title = titleController.text.trim();
                      if (title.isEmpty) return;
                      setSheetState(() => isCreating = true);
                      try {
                        final created = await ApiClient.createVoiceRoom(
                          title: title,
                          category: category,
                          isPrivate: isPrivate,
                          pin: isPrivate ? pinController.text.trim() : null,
                        );
                        if (!sheetContext.mounted) return;
                        Navigator.pop(sheetContext);
                        final newRoom = _VoiceRoomItem(
                          id: created['id'] as String,
                          roomCode: created['roomCode'] as String?,
                          title: created['title'] as String,
                          hostId: created['hostId'] as String? ??
                              ApiClient.currentUser?.id ??
                              '',
                          host: created['hostName'] as String? ?? 'You',
                          hostInitials: 'YO',
                          category: created['category'] as String? ?? category,
                          tagLabel: created['category'] as String? ?? category,
                          isPrivate: created['isPrivate'] == true,
                        );
                        await _openRoom(newRoom);
                      } catch (e) {
                        setSheetState(() => isCreating = false);
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              e.toString().replaceFirst('Exception: ', ''),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  children: [
                    // 1. Rooms Heading + Search Button
                    Row(
                      children: [
                        const Text(
                          'Rooms',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _inkPrimary,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: _cardBorder),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              setState(() {
                                _showRoomSearch = !_showRoomSearch;
                              });
                            },
                            icon: Icon(
                              _showRoomSearch
                                  ? Icons.close_rounded
                                  : Icons.search_rounded,
                              size: 20,
                              color: _showRoomSearch
                                  ? _accentIndigo
                                  : const Color(0xFF334155),
                            ),
                            tooltip: 'Search Room UID',
                          ),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<String>(
                          offset: const Offset(0, 42),
                          color: Colors.white,
                          elevation: 8,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: _cardBorder),
                          ),
                          tooltip: 'Create Room',
                          onSelected: (value) async {
                            if (value == 'temp') {
                              final created =
                                  await Navigator.of(context).push<Map<String, dynamic>>(
                                MaterialPageRoute(
                                  builder: (_) => const CreateVoiceRoomScreen(),
                                ),
                              );
                              if (created != null && mounted) {
                                final host =
                                    created['hostName'] as String? ?? 'You';
                                final newRoom = _VoiceRoomItem(
                                  id: created['id'] as String,
                                  roomCode: created['roomCode'] as String?,
                                  title: created['title'] as String? ?? 'Room',
                                  hostId: created['hostId'] as String? ??
                                      ApiClient.currentUser?.id ??
                                      '',
                                  host: host,
                                  hostInitials: host.length >= 2
                                      ? host.substring(0, 2).toUpperCase()
                                      : 'YO',
                                  hostAvatarUrl:
                                      ApiClient.currentUser?.avatarUrl,
                                  category:
                                      created['category'] as String? ?? 'Friends',
                                  tagLabel:
                                      created['category'] as String? ?? 'Friends',
                                  isPrivate: created['isPrivate'] == true,
                                );
                                await _openRoom(newRoom);
                              }
                            } else if (value == 'advance') {
                              if (_myAdvanceRoom != null) {
                                final r = _myAdvanceRoom!;
                                final host = r['hostName'] as String? ?? 'You';
                                await _openRoom(
                                  _VoiceRoomItem(
                                    id: r['id'] as String,
                                    roomCode: r['roomCode'] as String?,
                                    title: r['title'] as String? ?? 'My Room',
                                    hostId: r['hostId'] as String? ?? '',
                                    host: host,
                                    hostInitials: host.length >= 2
                                        ? host.substring(0, 2).toUpperCase()
                                        : 'YO',
                                    hostAvatarUrl:
                                        r['hostAvatarUrl'] as String?,
                                    category:
                                        r['category'] as String? ?? 'Friends',
                                    tagLabel:
                                        r['category'] as String? ?? 'Friends',
                                    isPrivate: r['isPrivate'] == true,
                                    isAdvance: true,
                                  ),
                                );
                              } else {
                                final purchased = await Navigator.of(context)
                                    .push<Map<String, dynamic>>(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const SubscribeAdvanceRoomScreen(),
                                  ),
                                );
                                if (purchased != null && mounted) {
                                  setState(() => _myAdvanceRoom = purchased);
                                  final host =
                                      purchased['hostName'] as String? ?? 'You';
                                  await _openRoom(
                                    _VoiceRoomItem(
                                      id: purchased['id'] as String,
                                      roomCode:
                                          purchased['roomCode'] as String?,
                                      title: purchased['title'] as String? ??
                                          'My Room',
                                      hostId:
                                          purchased['hostId'] as String? ?? '',
                                      host: host,
                                      hostInitials: host.length >= 2
                                          ? host.substring(0, 2).toUpperCase()
                                          : 'YO',
                                      hostAvatarUrl:
                                          ApiClient.currentUser?.avatarUrl,
                                      category:
                                          purchased['category'] as String? ??
                                              'Friends',
                                      tagLabel:
                                          purchased['category'] as String? ??
                                              'Friends',
                                      isPrivate: purchased['isPrivate'] == true,
                                      isAdvance: true,
                                    ),
                                  );
                                }
                              }
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem<String>(
                              value: 'temp',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.mic_none_rounded,
                                    size: 18,
                                    color: _accentIndigo,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    'Create Temporary Room',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'advance',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.workspace_premium_outlined,
                                    size: 18,
                                    color: Color(0xFFD97706),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    _myAdvanceRoom != null
                                        ? 'Enter My Advance Room'
                                        : 'Get Advance Room',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: _cardBorder),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.add_home_outlined,
                              size: 20,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Inline Full-Width Room UID Search Bar + Join Button
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      child: _showRoomSearch
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  4,
                                  5,
                                  4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: _accentIndigo.withValues(alpha: 0.35),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          _accentIndigo.withValues(alpha: 0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.tag_rounded,
                                      size: 18,
                                      color: _accentIndigo,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _roomUidController,
                                        keyboardType: TextInputType.number,
                                        autofocus: true,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: _inkPrimary,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'Enter 7-digit Room UID...',
                                          hintStyle: TextStyle(
                                            fontSize: 13,
                                            color: _inkSecondary,
                                            fontWeight: FontWeight.w400,
                                          ),
                                          border: InputBorder.none,
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: _joinByRoomCode,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFF6D28D9),
                                              Color(0xFF2563EB),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(22),
                                        ),
                                        child: const Text(
                                          'Join',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 14),

                    // 2. Hero Carousel Banner
                    SizedBox(
                      height: 152,
                      child: PageView.builder(
                        controller: _bannerController,
                        itemCount: _banners.length,
                        onPageChanged: (i) => setState(() => _bannerIndex = i),
                        itemBuilder: (context, index) {
                          final (title, highlight, subtitle, icon) =
                              _banners[index];
                          return Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF6D28D9),
                                  Color(0xFF4F46E5),
                                  Color(0xFF2563EB),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: _accentIndigo.withValues(alpha: 0.24),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        highlight,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFFDE68A),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        subtitle,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.white
                                              .withValues(alpha: 0.88),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ElevatedButton(
                                        onPressed: () {
                                          if (_rooms.isNotEmpty) {
                                            _openRoom(_rooms.first);
                                          } else {
                                            _showCreateRoomSheet();
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor: _accentIndigo,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 6,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                        ),
                                        child: const Text(
                                          'Join Now  ->',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 44,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_banners.length, (i) {
                        final active = i == _bannerIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: active
                                ? _accentIndigo
                                : const Color(0xFFCBD5E1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),

                    // 3. Text-Only Horizontal Category Slider (No Circles / No Icons)
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 22),
                        itemBuilder: (context, index) {
                          final label = _categories[index];
                          final selected = label == _selectedCategory;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedCategory = label;
                              });
                              _categoryPageController.animateToPage(
                                index,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              );
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: selected ? 15 : 14,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: selected
                                        ? _accentIndigo
                                        : _inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: selected ? 18 : 0,
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    color: _accentIndigo,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4. Swipeable Room List Pages (Slide surface to switch tags)
                    Expanded(
                      child: PageView.builder(
                        controller: _categoryPageController,
                        itemCount: _categories.length,
                        onPageChanged: (pageIndex) {
                          setState(() {
                            _selectedCategory = _categories[pageIndex];
                          });
                        },
                        itemBuilder: (context, pageIndex) {
                          final pageRooms =
                              _roomsForCategory(_categories[pageIndex]);
                          if (_isLoading && _rooms.isEmpty) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: _accentIndigo,
                              ),
                            );
                          }
                          if (pageRooms.isEmpty) {
                            return const Center(
                              child: Text(
                                'No rooms available',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: _inkSecondary,
                                ),
                              ),
                            );
                          }
                          return RefreshIndicator(
                            onRefresh: _loadRooms,
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 16),
                              itemCount: pageRooms.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                color: _cardBorder.withValues(alpha: 0.7),
                              ),
                              itemBuilder: (context, index) {
                                final room = pageRooms[index];
                                return GestureDetector(
                                  onTap: () => _openRoom(room),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        PZAvatar(
                                          initials: room.hostInitials,
                                          avatarUrl: room.hostAvatarUrl,
                                          size: 54,
                                          isOnline: true,
                                          isSpeaking: index == 0,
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
                                                      room.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: _inkPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (room.isPrivate) ...[
                                                    const SizedBox(width: 6),
                                                    const Icon(
                                                      Icons.lock_rounded,
                                                      size: 14,
                                                      color: AppColors.warning,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons.graphic_eq_rounded,
                                                    size: 14,
                                                    color: _accentIndigo,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    room.tagLabel,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: _accentIndigo,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Flexible(
                                                    child: Text(
                                                      '• ${room.host}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: _inkSecondary,
                                                      ),
                                                    ),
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
                              },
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

class _VoiceRoomItem {
  const _VoiceRoomItem({
    required this.id,
    this.roomCode,
    required this.title,
    required this.hostId,
    required this.host,
    required this.hostInitials,
    this.hostAvatarUrl,
    required this.category,
    required this.tagLabel,
    this.roomMode = 'normal',
    required this.isPrivate,
    this.isAdvance = false,
  });

  final String id;
  final String? roomCode;
  final String title;
  final String hostId;
  final String host;
  final String hostInitials;
  final String? hostAvatarUrl;
  final String category;
  final String tagLabel;
  final String roomMode;
  final bool isPrivate;
  final bool isAdvance;
}
