import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'socket_service.dart';

/// Authenticated PlayZone user session data.
class UserSession {
  const UserSession({
    required this.id,
    required this.publicId,
    required this.email,
    required this.displayName,
    required this.avatarId,
    this.avatarUrl,
    required this.signature,
    this.gender = '',
    this.birthday = '',
    this.region = '🇮🇳 India',
    required this.xp,
    required this.level,
    required this.coins,
    required this.charm,
    required this.squadName,
    required this.allowFriendRequests,
    required this.friendsOnlyInvites,
    required this.showOnlineStatus,
    required this.titles,
  });

  final String id;
  final String publicId;
  final String email;
  final String displayName;
  final String avatarId;
  final String? avatarUrl;
  final String signature;
  final String gender;
  final String birthday;
  final String region;
  final int xp;
  final int level;
  final int coins;
  final int charm;
  final String squadName;
  final bool allowFriendRequests;
  final bool friendsOnlyInvites;
  final bool showOnlineStatus;
  final List<Map<String, dynamic>> titles;

  String get initials {
    final cleaned = displayName.trim();
    if (cleaned.length >= 2) {
      return cleaned.substring(0, 2).toUpperCase();
    }
    return cleaned.isEmpty ? 'PZ' : cleaned.toUpperCase();
  }

  UserSession copyWithCoins(int newCoins) {
    return UserSession(
      id: id,
      publicId: publicId,
      email: email,
      displayName: displayName,
      avatarId: avatarId,
      avatarUrl: avatarUrl,
      signature: signature,
      gender: gender,
      birthday: birthday,
      region: region,
      xp: xp,
      level: level,
      coins: newCoins,
      charm: charm,
      squadName: squadName,
      allowFriendRequests: allowFriendRequests,
      friendsOnlyInvites: friendsOnlyInvites,
      showOnlineStatus: showOnlineStatus,
      titles: titles,
    );
  }

  UserSession copyWithStats({int? coins, int? charm, int? level}) {
    return UserSession(
      id: id,
      publicId: publicId,
      email: email,
      displayName: displayName,
      avatarId: avatarId,
      avatarUrl: avatarUrl,
      signature: signature,
      gender: gender,
      birthday: birthday,
      region: region,
      xp: xp,
      level: level ?? this.level,
      coins: coins ?? this.coins,
      charm: charm ?? this.charm,
      squadName: squadName,
      allowFriendRequests: allowFriendRequests,
      friendsOnlyInvites: friendsOnlyInvites,
      showOnlineStatus: showOnlineStatus,
      titles: titles,
    );
  }

  factory UserSession.fromJson(Map<String, dynamic> json) {
    final rawTitles = (json['titles'] as List<dynamic>?) ?? const [];
    return UserSession(
      id: json['id'] as String? ?? '',
      publicId: json['publicId'] as String? ?? '00000000',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'PlayerOne',
      avatarId: json['avatarId'] as String? ?? 'avatar_1',
      avatarUrl: json['avatarUrl'] as String?,
      signature: json['signature'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      birthday: json['birthday'] as String? ?? '',
      region: json['region'] as String? ?? '🇮🇳 India',
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 1,
      coins: (json['coins'] as num?)?.toInt() ?? 2500,
      charm: (json['charm'] as num?)?.toInt() ?? 0,
      squadName: json['squadName'] as String? ?? 'PLAYZONE',
      allowFriendRequests: json['allowFriendRequests'] as bool? ?? true,
      friendsOnlyInvites: json['friendsOnlyInvites'] as bool? ?? false,
      showOnlineStatus: json['showOnlineStatus'] as bool? ?? true,
      titles: rawTitles.cast<Map<String, dynamic>>(),
    );
  }
}

/// Centralized REST API client & JWT session manager for PlayZone.
class ApiClient {
  ApiClient._();

  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:4000',
  );

  static const String _tokenKey = 'pz_jwt_token';

  static String? _token;
  static String? get token => _token;
  static final ValueNotifier<int> userRevision = ValueNotifier<int>(0);
  static UserSession? _currentUser;
  static UserSession? get currentUser => _currentUser;
  static set currentUser(UserSession? user) {
    _currentUser = user;
    userRevision.value++;
  }

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  /// Loads saved JWT from disk and verifies session with `/api/users/me`.
  static Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    if (savedToken == null || savedToken.isEmpty) return false;

    _token = savedToken;
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/users/me'), headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        currentUser = UserSession.fromJson(data['user'] as Map<String, dynamic>);
        SocketService.connect();
        return true;
      }
    } catch (_) {
      // Backend unreachable or token invalid -> fall back to login
    }
    return false;
  }

  static Future<void> _saveAuth(String token, Map<String, dynamic> userJson) async {
    _token = token;
    currentUser = UserSession.fromJson(userJson);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    SocketService.connect();
  }

  static Future<void> signup({
    required String displayName,
    required String email,
    required String password,
    required String avatarId,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/signup'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'displayName': displayName,
            'email': email,
            'password': password,
            'avatarId': avatarId,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Signup failed');
    }

    await _saveAuth(
      data['token'] as String,
      data['user'] as Map<String, dynamic>,
    );
  }

  static Future<void> login({
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Login failed');
    }

    await _saveAuth(
      data['token'] as String,
      data['user'] as Map<String, dynamic>,
    );
  }

  static String resolveImageUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return '';
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    return '$baseUrl$rawUrl';
  }

  static Future<String> uploadAvatar({
    required List<int> bytes,
    String mimeType = 'image/jpeg',
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/users/me/avatar'),
          headers: _headers,
          body: jsonEncode({
            'imageBase64': base64Encode(bytes),
            'mimeType': mimeType,
          }),
        )
        .timeout(const Duration(seconds: 15));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to upload photo');
    }
    currentUser = UserSession.fromJson(data['user'] as Map<String, dynamic>);
    return data['avatarUrl'] as String? ?? '';
  }

  static Future<void> updateProfile({
    required String displayName,
    required String signature,
    String? gender,
    String? birthday,
    String? region,
  }) async {
    final response = await http
        .put(
          Uri.parse('$baseUrl/api/users/me'),
          headers: _headers,
          body: jsonEncode({
            'displayName': displayName,
            'signature': signature,
            if (gender != null) 'gender': gender,
            if (birthday != null) 'birthday': birthday,
            if (region != null) 'region': region,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to update profile');
    }

    currentUser = UserSession.fromJson(data['user'] as Map<String, dynamic>);
  }

  static Future<void> updatePrivacy({
    bool? allowFriendRequests,
    bool? friendsOnlyInvites,
    bool? showOnlineStatus,
  }) async {
    final response = await http
        .put(
          Uri.parse('$baseUrl/api/users/me/privacy'),
          headers: _headers,
          body: jsonEncode({
            'allowFriendRequests': allowFriendRequests,
            'friendsOnlyInvites': friendsOnlyInvites,
            'showOnlineStatus': showOnlineStatus,
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to update privacy settings');
    }

    currentUser = UserSession.fromJson(data['user'] as Map<String, dynamic>);
  }

  static Future<void> refreshMe() async {
    if (_token == null || _token!.isEmpty) return;
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/users/me'), headers: _headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        currentUser = UserSession.fromJson(data['user'] as Map<String, dynamic>);
      }
    } catch (_) {}
  }

  static Future<void> logout() async {
    SocketService.disconnect();
    _token = null;
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  // --- Phase 4: Friends, Chat, Safety & Notifications ---

  static Future<List<Map<String, dynamic>>> searchPlayers(String query) async {
    final uri = Uri.parse(
      '$baseUrl/api/friends/search?q=${Uri.encodeQueryComponent(query)}',
    );
    final response =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Search failed');
    }
    return (data['players'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<void> sendFriendRequest(String targetUserId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/friends/request'),
          headers: _headers,
          body: jsonEncode({'targetUserId': targetUserId}),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to send request');
    }
  }

  static Future<Map<String, List<Map<String, dynamic>>>>
      getFriendRequests() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/friends/requests'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load requests');
    }
    return {
      'incoming':
          (data['incoming'] as List<dynamic>).cast<Map<String, dynamic>>(),
      'sent': (data['sent'] as List<dynamic>).cast<Map<String, dynamic>>(),
    };
  }

  static Future<void> respondFriendRequest({
    required String requestId,
    required String action,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/friends/respond'),
          headers: _headers,
          body: jsonEncode({'requestId': requestId, 'action': action}),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Failed to respond');
    }
  }

  static Future<void> cancelFriendRequest(String requestId) async {
    final response = await http
        .delete(
          Uri.parse(
            '$baseUrl/api/friends/request/${Uri.encodeComponent(requestId)}',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Failed to cancel request');
    }
  }

  static Future<List<Map<String, dynamic>>> getFriends() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/friends'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load friends');
    }
    return (data['friends'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> getChatHistory(
    String friendId,
  ) async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/chat/$friendId'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load chat');
    }
    return (data['messages'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> getNotifications() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/notifications'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load notifications');
    }
    return (data['notifications'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
  }

  static Future<void> markAllNotificationsRead() async {
    await http
        .put(Uri.parse('$baseUrl/api/notifications/read-all'), headers: _headers)
        .timeout(const Duration(seconds: 6));
  }

  static Future<void> blockUser(String targetUserId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/safety/block'),
          headers: _headers,
          body: jsonEncode({'targetUserId': targetUserId}),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw Exception('Failed to block user');
    }
  }

  static Future<List<Map<String, dynamic>>> getBlockedUsers() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/safety/blocked'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load blocked users');
    }
    return (data['blocked'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<void> unblockUser(String targetUserId) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/safety/block/$targetUserId'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw Exception('Failed to unblock user');
    }
  }

  static Future<void> reportUser({
    required String targetUserId,
    required String reason,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/safety/report'),
          headers: _headers,
          body: jsonEncode({'targetUserId': targetUserId, 'reason': reason}),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 201) {
      throw Exception('Failed to submit report');
    }
  }

  // --- Phase 5: Voice Rooms & Moderation ---

  static Future<List<Map<String, dynamic>>> getVoiceRooms({
    String category = 'All',
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/rooms?category=${Uri.encodeQueryComponent(category)}',
    );
    final response =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load voice rooms');
    }
    return (data['rooms'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> createVoiceRoom({
    required String title,
    required String category,
    required bool isPrivate,
    String? pin,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'category': category,
            'isPrivate': isPrivate,
            'pin': pin,
          }),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to create room');
    }
    return data['room'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> joinVoiceRoom(
    String roomId, {
    String? pin,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/join'),
          headers: _headers,
          body: jsonEncode({'pin': pin}),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to join room');
    }
    return data;
  }

  static Future<Map<String, dynamic>> joinVoiceRoomByCode(
    String roomCode, {
    String? pin,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/code/${Uri.encodeComponent(roomCode)}/join'),
          headers: _headers,
          body: jsonEncode({'pin': pin}),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to join room');
    }
    return data;
  }

  static Future<Map<String, dynamic>> updateVoiceRoomSettings({
    required String roomId,
    String? title,
    String? announcement,
    String? category,
    bool? banTextChat,
    bool? isPrivate,
    String? pin,
    String? backgroundKey,
    String? roomMode,
    String? videoId,
  }) async {
    final body = <String, dynamic>{
      'title': ?title,
      'announcement': ?announcement,
      'category': ?category,
      'banTextChat': ?banTextChat,
      'isPrivate': ?isPrivate,
      'pin': ?pin,
      'backgroundKey': ?backgroundKey,
      'roomMode': ?roomMode,
      'videoId': ?videoId,
    };
    final response = await http
        .patch(
          Uri.parse('$baseUrl/api/rooms/$roomId'),
          headers: _headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to update room settings');
    }
    return data['room'] as Map<String, dynamic>;
  }

  static Future<void> deleteVoiceRoom(String roomId) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/rooms/$roomId'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Failed to close room');
    }
  }

  static Future<Map<String, dynamic>?> getMyAdvanceRoom() async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/rooms/advance/mine'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load Advance Room');
    }
    final raw = data['room'];
    return raw is Map<String, dynamic> ? raw : null;
  }

  static Future<List<String>> refreshAdvanceRoomIds({
    bool chargeFee = false,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/advance/refresh-ids'),
          headers: _headers,
          body: jsonEncode({'chargeFee': chargeFee}),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to generate room IDs');
    }
    if (data['coins'] is num && currentUser != null) {
      currentUser = currentUser!.copyWithCoins((data['coins'] as num).toInt());
    }
    return (data['ids'] as List<dynamic>).map((e) => e.toString()).toList();
  }

  static Future<Map<String, dynamic>> purchaseAdvanceRoom(
    String roomCode,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/advance/purchase'),
          headers: _headers,
          body: jsonEncode({'roomCode': roomCode}),
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to purchase Advance Room');
    }
    if (data['coins'] is num && currentUser != null) {
      currentUser = currentUser!.copyWithCoins((data['coins'] as num).toInt());
    }
    return data['room'] as Map<String, dynamic>;
  }

  static Future<String> uploadRoomCover({
    required String roomId,
    required List<int> bytes,
    String mimeType = 'image/jpeg',
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/cover'),
          headers: _headers,
          body: jsonEncode({
            'imageBase64': base64Encode(bytes),
            'mimeType': mimeType,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to upload room cover');
    }
    return data['coverUrl'] as String? ?? '';
  }

  static Future<Map<String, dynamic>> toggleFollowRoom(String roomId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/follow'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to follow room');
    }
    return data;
  }

  static Future<Map<String, dynamic>> joinRoomAsMember(String roomId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/join-member'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to join room');
    }
    return data;
  }

  static Future<Map<String, dynamic>> leaveRoomMembership(String roomId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/leave-member'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to leave membership');
    }
    return data;
  }

  static Future<List<Map<String, dynamic>>> getRoomAdmins(String roomId) async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/rooms/$roomId/admins'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load room admins');
    }
    return (data['admins'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> getRoomMembers(
    String roomId,
  ) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/rooms/$roomId/members'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load room members');
    }
    return (data['members'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> addRoomAdmins(
    String roomId,
    List<String> userIds,
  ) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/admins'),
          headers: _headers,
          body: jsonEncode({'userIds': userIds}),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to add admins');
    }
    return (data['admins'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> removeRoomAdmin(
    String roomId,
    String targetUserId,
  ) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/rooms/$roomId/admins/$targetUserId'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to remove admin');
    }
    return (data['admins'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<void> moderateVoiceRoom({
    required String roomId,
    required String targetUserId,
    required String action,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/rooms/$roomId/moderate'),
          headers: _headers,
          body: jsonEncode({'targetUserId': targetUserId, 'action': action}),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Moderation failed');
    }
  }

  // --- Phase 6: Games Stats & Invites ---

  static Future<Map<String, dynamic>> getGameStats() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/games/stats'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load game stats');
    }
    return data;
  }

  static Future<void> sendGameInvite({
    required String targetUserId,
    required String gameType,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/games/invite'),
          headers: _headers,
          body: jsonEncode({
            'targetUserId': targetUserId,
            'gameType': gameType,
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Failed to send invite');
    }
  }

  // --- Economy, Gifting & Tasks ---

  static Future<List<Map<String, dynamic>>> getGifts() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/economy/gifts'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load gifts');
    }
    return (data['gifts'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> sendGift({
    required String receiverId,
    required String giftId,
    int quantity = 1,
    String? roomId,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/economy/gifts/send'),
          headers: _headers,
          body: jsonEncode({
            'receiverId': receiverId,
            'giftId': giftId,
            'quantity': quantity,
            'roomId': ?roomId,
          }),
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to send gift');
    }
    await restoreSession();
    return data;
  }

  static Future<List<Map<String, dynamic>>> getTasks() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/economy/tasks'), headers: _headers)
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load tasks');
    }
    return (data['tasks'] as List<dynamic>).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> claimTask(String taskId) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/economy/tasks/$taskId/claim'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to claim task');
    }
    await restoreSession();
    return data;
  }

  static Future<void> purchaseCoins(int amount) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/economy/purchase'),
          headers: _headers,
          body: jsonEncode({'amount': amount}),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      throw Exception(data['error'] ?? 'Top-up failed');
    }
    await restoreSession();
  }

  static Future<Map<String, dynamic>> getUserAdvanceRooms(
    String userId,
  ) async {
    final response = await http
        .get(
          Uri.parse(
            '$baseUrl/api/rooms/user/${Uri.encodeComponent(userId)}/advance',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load user rooms');
    }
    return data;
  }

  static Future<Map<String, dynamic>> getUserProfile(
    String userIdOrPublicId,
  ) async {
    final response = await http
        .get(
          Uri.parse('$baseUrl/api/users/${Uri.encodeComponent(userIdOrPublicId)}'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 6));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load profile');
    }
    return data;
  }

  // Moments
  static Future<List<Map<String, dynamic>>> fetchUserMoments(
    String userIdOrPublicId,
  ) async {
    final response = await http
        .get(
          Uri.parse(
            '$baseUrl/api/moments/user/${Uri.encodeComponent(userIdOrPublicId)}',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load moments');
    }
    final list = data['moments'] as List<dynamic>? ?? const [];
    return list.cast<Map<String, dynamic>>();
  }

  static Future<List<Map<String, dynamic>>> searchMomentYouTube(
    String query,
  ) async {
    final response = await http
        .get(
          Uri.parse(
            '$baseUrl/api/moments/youtube-search?q=${Uri.encodeQueryComponent(query)}',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 10));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to search music');
    }
    final list = data['results'] as List<dynamic>? ?? const [];
    return list.cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> createMoment({
    String content = '',
    List<int>? imageBytes,
    String mimeType = 'image/jpeg',
    String mediaType = 'image',
    String? musicTitle,
    String? musicArtist,
    String? musicUrl,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/moments'),
          headers: _headers,
          body: jsonEncode({
            'content': content,
            'mediaType': mediaType,
            if (imageBytes != null && imageBytes.isNotEmpty)
              'imageBase64': base64Encode(imageBytes),
            if (imageBytes != null && imageBytes.isNotEmpty)
              'mimeType': mimeType,
            if (musicTitle != null && musicTitle.isNotEmpty)
              'musicTitle': musicTitle,
            if (musicArtist != null && musicArtist.isNotEmpty)
              'musicArtist': musicArtist,
            if (musicUrl != null && musicUrl.isNotEmpty) 'musicUrl': musicUrl,
          }),
        )
        .timeout(const Duration(seconds: 25));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to post moment');
    }
    return data['moment'] as Map<String, dynamic>;
  }

  static Future<void> deleteMoment(String momentId) async {
    final response = await http
        .delete(
          Uri.parse('$baseUrl/api/moments/${Uri.encodeComponent(momentId)}'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to delete moment');
    }
  }

  static Future<Map<String, dynamic>> toggleMomentLike(String momentId) async {
    final response = await http
        .post(
          Uri.parse(
            '$baseUrl/api/moments/${Uri.encodeComponent(momentId)}/like',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to update like');
    }
    return data;
  }

  static Future<Map<String, dynamic>> addMomentComment({
    required String momentId,
    required String content,
  }) async {
    final response = await http
        .post(
          Uri.parse(
            '$baseUrl/api/moments/${Uri.encodeComponent(momentId)}/comments',
          ),
          headers: _headers,
          body: jsonEncode({'content': content}),
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to post comment');
    }
    return data;
  }

  // Profile Visitors / Stats
  static Future<void> recordProfileVisit(String userIdOrPublicId) async {
    try {
      await http
          .post(
            Uri.parse(
              '$baseUrl/api/users/${Uri.encodeComponent(userIdOrPublicId)}/visit',
            ),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> fetchMyVisitors() async {
    final response = await http
        .get(Uri.parse('$baseUrl/api/users/me/visitors'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load visitors');
    }
    return data;
  }

  static Future<void> markVisitorsSeen() async {
    try {
      await http
          .post(
            Uri.parse('$baseUrl/api/users/me/visitors/seen'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<void> clearAllVisitors() async {
    final response = await http
        .delete(Uri.parse('$baseUrl/api/users/me/visitors'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to clear visitors');
    }
  }

  static Future<Map<String, dynamic>> sendPrivateMessage({
    required String friendId,
    required String content,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/chat/${Uri.encodeComponent(friendId)}'),
          headers: _headers,
          body: jsonEncode({'content': content}),
        )
        .timeout(const Duration(seconds: 12));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Failed to send message');
    }
    return data['message'] as Map<String, dynamic>;
  }

  // Chat Settings
  static Future<Map<String, dynamic>> fetchChatSettings(
    String friendId,
  ) async {
    final response = await http
        .get(
          Uri.parse(
            '$baseUrl/api/chat/${Uri.encodeComponent(friendId)}/settings',
          ),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to load chat settings');
    }
    return data;
  }

  static Future<Map<String, dynamic>> updateChatSettings({
    required String friendId,
    bool? muteNotifications,
    bool? blockGameInvites,
  }) async {
    final response = await http
        .put(
          Uri.parse(
            '$baseUrl/api/chat/${Uri.encodeComponent(friendId)}/settings',
          ),
          headers: _headers,
          body: jsonEncode({
            if (muteNotifications != null)
              'muteNotifications': muteNotifications,
            if (blockGameInvites != null) 'blockGameInvites': blockGameInvites,
          }),
        )
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'Failed to update chat settings');
    }
    return data;
  }
}
