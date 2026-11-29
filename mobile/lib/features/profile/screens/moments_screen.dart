import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';

/// Dark-themed Moments feed screen matching the PlayZone purple atmospheric UI.
class MomentsScreen extends StatefulWidget {
  const MomentsScreen({
    super.key,
    required this.targetUserId,
    required this.displayName,
    this.isOwnProfile = true,
  });

  final String targetUserId;
  final String displayName;
  final bool isOwnProfile;

  @override
  State<MomentsScreen> createState() => _MomentsScreenState();
}

class _MomentsScreenState extends State<MomentsScreen> {
  static const _bgDark = Color(0xFF0E0C1A);
  static const _cardBg = Color(0xFF171424);
  static const _cardBorder = Color(0xFF262238);
  static const _textMuted = Color(0xFF9E99B0);

  List<Map<String, dynamic>> _moments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMoments();
  }

  Future<void> _loadMoments() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiClient.fetchUserMoments(widget.targetUserId);
      if (!mounted) return;
      setState(() {
        _moments = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _openCreateMoment() async {
    final created = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const CreateMomentScreen()),
    );
    if (created != null && mounted) {
      setState(() {
        _moments.insert(0, created);
      });
    }
  }

  Future<void> _toggleLike(int index) async {
    final moment = _moments[index];
    final id = moment['id'] as String? ?? '';
    if (id.isEmpty) return;

    final wasLiked = moment['likedByMe'] == true;
    final oldCount = (moment['likeCount'] as num?)?.toInt() ?? 0;

    setState(() {
      _moments[index] = {
        ...moment,
        'likedByMe': !wasLiked,
        'likeCount': wasLiked ? (oldCount > 0 ? oldCount - 1 : 0) : oldCount + 1,
      };
    });

    try {
      final res = await ApiClient.toggleMomentLike(id);
      if (!mounted) return;
      setState(() {
        _moments[index] = {
          ..._moments[index],
          'likedByMe': res['liked'] == true,
          'likeCount':
              (res['likeCount'] as num?)?.toInt() ?? _moments[index]['likeCount'],
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _moments[index] = {
          ..._moments[index],
          'likedByMe': wasLiked,
          'likeCount': oldCount,
        };
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _deleteMoment(int index) async {
    final moment = _moments[index];
    final id = moment['id'] as String? ?? '';
    if (id.isEmpty) return;

    try {
      await ApiClient.deleteMoment(id);
      if (!mounted) return;
      setState(() => _moments.removeAt(index));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _openCommentsSheet(int index) {
    final moment = _moments[index];
    final momentId = moment['id'] as String? ?? '';
    if (momentId.isEmpty) return;

    final comments = List<Map<String, dynamic>>.from(
      (moment['comments'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>(),
    );
    final commentCtrl = TextEditingController();
    bool sending = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171424),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.62,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4B4760),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
                      child: Row(
                        children: [
                          Text(
                            'Comments (${comments.length})',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: _cardBorder),
                    Expanded(
                      child: comments.isEmpty
                          ? const Center(
                              child: Text(
                                'No comments yet. Be the first!',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 13.5,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: comments.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (_, i) {
                                final c = comments[i];
                                final name =
                                    c['authorName'] as String? ?? 'Player';
                                final initials = name.length >= 2
                                    ? name.substring(0, 2).toUpperCase()
                                    : 'PL';
                                final avatarUrl =
                                    c['authorAvatarUrl'] as String?;
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    PZAvatar(
                                      avatarUrl: avatarUrl,
                                      initials: initials,
                                      size: 34,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(11),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF211E30),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              c['content'] as String? ?? '',
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                color: Color(0xFFE2E8F0),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: _cardBorder)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: commentCtrl,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Add a comment...',
                                hintStyle: const TextStyle(color: _textMuted),
                                filled: true,
                                fillColor: const Color(0xFF211E30),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: sending
                                ? null
                                : () async {
                                    final text = commentCtrl.text.trim();
                                    if (text.isEmpty) return;
                                    setSheetState(() => sending = true);
                                    try {
                                      final res =
                                          await ApiClient.addMomentComment(
                                        momentId: momentId,
                                        content: text,
                                      );
                                      final newComment = res['comment']
                                          as Map<String, dynamic>;
                                      commentCtrl.clear();
                                      setSheetState(() {
                                        comments.add(newComment);
                                        sending = false;
                                      });
                                      if (mounted) {
                                        setState(() {
                                          _moments[index] = {
                                            ..._moments[index],
                                            'comments': comments,
                                            'commentCount':
                                                (res['commentCount'] as num?)
                                                        ?.toInt() ??
                                                    comments.length,
                                          };
                                        });
                                      }
                                    } catch (e) {
                                      setSheetState(() => sending = false);
                                      if (mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              e
                                                  .toString()
                                                  .replaceFirst(
                                                    'Exception: ',
                                                    '',
                                                  ),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF8B63F6),
                              ),
                              alignment: Alignment.center,
                              child: sending
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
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
          },
        );
      },
    );
  }

  String _relativeTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Top Header Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFF1F1C2E)),
                    ),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(_moments.length),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF1A172B),
                            border: Border.all(color: const Color(0xFF2A263F)),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Text(
                        'Moments',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      if (widget.isOwnProfile)
                        GestureDetector(
                          onTap: _openCreateMoment,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFE07BF3), Color(0xFF8B63F6)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFA855F7)
                                      .withValues(alpha: 0.45),
                                  blurRadius: 14,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Body
                Expanded(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFA78BFA),
                          ),
                        )
                      : _error != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    style: const TextStyle(color: _textMuted),
                                  ),
                                  const SizedBox(height: 10),
                                  TextButton(
                                    onPressed: _loadMoments,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          : _moments.isEmpty
                              ? _buildEmptyState()
                              : RefreshIndicator(
                                  onRefresh: _loadMoments,
                                  child: ListView.separated(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      14,
                                      14,
                                      24,
                                    ),
                                    itemCount: _moments.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 14),
                                    itemBuilder: (context, index) =>
                                        _buildMomentCard(index),
                                  ),
                                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Align(
      alignment: const Alignment(0, -0.58),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFF2B1626),
                borderRadius: BorderRadius.circular(18),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.camera_alt_outlined,
                color: Color(0xFFF472B6),
                size: 30,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.isOwnProfile
                  ? 'You have no Moments yet'
                  : 'No Moments yet',
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Share a photo or a video with everyone here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: _textMuted,
              ),
            ),
            if (widget.isOwnProfile) ...[
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _openCreateMoment,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF9370F8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Create Reel',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMomentCard(int index) {
    final m = _moments[index];
    final authorName = m['authorName'] as String? ?? 'Player';
    final initials = authorName.length >= 2
        ? authorName.substring(0, 2).toUpperCase()
        : 'PL';
    final avatarUrl = m['authorAvatarUrl'] as String?;
    final content = m['content'] as String? ?? '';
    final imageUrl = m['imageUrl'] as String? ?? '';
    final mediaType = m['mediaType'] as String? ?? 'image';
    final musicTitle = m['musicTitle'] as String? ?? '';
    final likeCount = (m['likeCount'] as num?)?.toInt() ?? 0;
    final likedByMe = m['likedByMe'] == true;
    final commentCount = (m['commentCount'] as num?)?.toInt() ?? 0;
    final isAuthor = m['userId'] == ApiClient.currentUser?.id;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFFBBF24),
                    width: 1.8,
                  ),
                ),
                child: PZAvatar(
                  avatarUrl: avatarUrl,
                  initials: initials,
                  size: 40,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _relativeTime(m['createdAt'] as String?),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (isAuthor)
                PopupMenuButton<String>(
                  color: const Color(0xFF1F1C2E),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFF322D48)),
                  ),
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: _textMuted,
                    size: 22,
                  ),
                  onSelected: (v) {
                    if (v == 'delete') _deleteMoment(index);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFF87171),
                            size: 19,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete',
                            style: TextStyle(
                              color: Color(0xFFF87171),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          if (content.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              content,
              style: const TextStyle(
                fontSize: 14.5,
                color: Colors.white,
                height: 1.4,
              ),
            ),
          ],

          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: mediaType == 'video'
                  ? Container(
                      height: 210,
                      width: double.infinity,
                      color: const Color(0xFF0A0814),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Video Moment',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: Image.network(
                        ApiClient.resolveImageUrl(imageUrl),
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          height: 160,
                          color: const Color(0xFF1F1C2E),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.broken_image_outlined,
                            color: _textMuted,
                          ),
                        ),
                      ),
                    ),
            ),
          ],

          if (musicTitle.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF231F36),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.headphones_rounded,
                    color: Color(0xFFA78BFA),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      musicTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFD8B4FE),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              GestureDetector(
                onTap: () => _toggleLike(index),
                child: Row(
                  children: [
                    Icon(
                      likedByMe
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: likedByMe
                          ? const Color(0xFFF472B6)
                          : _textMuted,
                      size: 21,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$likeCount',
                      style: TextStyle(
                        color: likedByMe
                            ? const Color(0xFFF472B6)
                            : _textMuted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => _openCommentsSheet(index),
                child: Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: _textMuted,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$commentCount',
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (likeCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              '$likeCount liked this',
              style: const TextStyle(
                color: _textMuted,
                fontSize: 12.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dark-themed Create Post screen matching the PlayZone Moments UI.
class CreateMomentScreen extends StatefulWidget {
  const CreateMomentScreen({super.key});

  @override
  State<CreateMomentScreen> createState() => _CreateMomentScreenState();
}

class _CreateMomentScreenState extends State<CreateMomentScreen> {
  static const _bgDark = Color(0xFF0E0C1A);
  static const _textMuted = Color(0xFF9E99B0);
  static const _borderSubtle = Color(0xFF221E32);

  final TextEditingController _captionCtrl = TextEditingController();
  final FocusNode _captionFocus = FocusNode();

  Uint8List? _mediaBytes;
  String _mediaMime = 'image/jpeg';
  String _mediaType = 'image'; // 'image' or 'video'

  Map<String, dynamic>? _selectedMusic;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _captionFocus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _captionCtrl.dispose();
    _captionFocus.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 84,
        maxWidth: 1440,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final lower = picked.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      if (!mounted) return;
      setState(() {
        _mediaBytes = bytes;
        _mediaMime = mime;
        _mediaType = 'image';
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick photo: $e')),
      );
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await ImagePicker().pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 2),
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 15 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video must be under 15 MB')),
        );
        return;
      }
      final lower = picked.name.toLowerCase();
      final mime = lower.endsWith('.mov')
          ? 'video/quicktime'
          : lower.endsWith('.webm')
              ? 'video/webm'
              : 'video/mp4';
      if (!mounted) return;
      setState(() {
        _mediaBytes = bytes;
        _mediaMime = mime;
        _mediaType = 'video';
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick video: $e')),
      );
    }
  }

  void _showMediaChoiceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF171424),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF4B4760),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(
                Icons.image_outlined,
                color: Color(0xFFA78BFA),
              ),
              title: const Text(
                'Choose Photo',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickPhoto();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.movie_outlined,
                color: Color(0xFFEC6EEB),
              ),
              title: const Text(
                'Choose Video',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickVideo();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddMusicSheet() async {
    final track = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddMusicSheet(),
    );
    if (track != null && mounted) {
      setState(() => _selectedMusic = track);
    }
  }

  void _showComingSoon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label is coming soon!')),
    );
  }

  Future<void> _submitPost() async {
    final caption = _captionCtrl.text.trim();
    if (caption.isEmpty && _mediaBytes == null) return;
    setState(() => _posting = true);
    try {
      final created = await ApiClient.createMoment(
        content: caption,
        imageBytes: _mediaBytes,
        mimeType: _mediaMime,
        mediaType: _mediaType,
        musicTitle: _selectedMusic?['title'] as String?,
        musicArtist: _selectedMusic?['channel'] as String?,
        musicUrl: _selectedMusic?['url'] as String?,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiClient.currentUser;
    final displayName = user?.displayName ?? 'Player';
    final initials = displayName.length >= 2
        ? displayName.substring(0, 2).toUpperCase()
        : 'PL';
    final canPost =
        (_captionCtrl.text.trim().isNotEmpty || _mediaBytes != null) &&
        !_posting;

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Top Bar: X | Create Post | Post
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: _borderSubtle),
                    ),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF1A172B),
                            border: Border.all(color: const Color(0xFF2A263F)),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Text(
                          'Create Post',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: canPost ? _submitPost : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: canPost
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFFEC6EEB),
                                      Color(0xFF9370F8),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  )
                                : null,
                            color: canPost ? null : const Color(0xFF3E2E5C),
                          ),
                          child: _posting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Post',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: canPost
                                        ? Colors.white
                                        : const Color(0xFF7D7496),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Form Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Avatar + Caption Box
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF5D4B8C),
                                  width: 1.5,
                                ),
                              ),
                              child: PZAvatar(
                                avatarUrl: user?.avatarUrl,
                                initials: initials,
                                size: 42,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: _captionFocus.hasFocus ||
                                        _captionCtrl.text.isNotEmpty
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      )
                                    : EdgeInsets.zero,
                                decoration: _captionFocus.hasFocus ||
                                        _captionCtrl.text.isNotEmpty
                                    ? BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.75),
                                          width: 1.1,
                                        ),
                                      )
                                    : null,
                                child: TextField(
                                  controller: _captionCtrl,
                                  focusNode: _captionFocus,
                                  onChanged: (_) => setState(() {}),
                                  minLines: 3,
                                  maxLines: 6,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Share a moment with PlayZone...',
                                    hintStyle: TextStyle(
                                      color: Color(0xFF7D7890),
                                      fontSize: 15.5,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Attached media + Dashed Add Photo/Video box
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            if (_mediaBytes != null)
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      width: 112,
                                      height: 112,
                                      color: const Color(0xFF0A0814),
                                      child: _mediaType == 'video'
                                          ? const Center(
                                              child: Icon(
                                                Icons.videocam_rounded,
                                                color: Colors.white,
                                                size: 34,
                                              ),
                                            )
                                          : Image.memory(
                                              _mediaBytes!,
                                              fit: BoxFit.cover,
                                            ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: GestureDetector(
                                      onTap: () => setState(() {
                                        _mediaBytes = null;
                                      }),
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.65),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            GestureDetector(
                              onTap: _showMediaChoiceSheet,
                              child: CustomPaint(
                                painter: _DashedRectPainter(
                                  color: const Color(0xFF47415F),
                                  radius: 14,
                                ),
                                child: Container(
                                  width: 112,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF171424),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        color: _textMuted,
                                        size: 24,
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        'Add Photo/Video',
                                        style: TextStyle(
                                          color: _textMuted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),
                        const Divider(height: 1, color: _borderSubtle),

                        // Music Row
                        InkWell(
                          onTap: _openAddMusicSheet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1B2E),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.headphones_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Text(
                                  'Music',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    _selectedMusic == null
                                        ? 'None'
                                        : (_selectedMusic!['title']
                                                as String? ??
                                            'Selected track'),
                                    textAlign: TextAlign.right,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _textMuted,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: _textMuted,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_selectedMusic != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedMusic = null),
                              child: const Text(
                                'Remove music',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 12.5,
                                  decoration: TextDecoration.underline,
                                  decorationColor: _textMuted,
                                ),
                              ),
                            ),
                          ),

                        const Divider(height: 1, color: _borderSubtle),

                        // Audience Row (Coming Soon)
                        InkWell(
                          onTap: () => _showComingSoon('Audience'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1B2E),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.language_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Text(
                                  'Audience',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                const Text(
                                  'Feed (Friends)',
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: _textMuted,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1, color: _borderSubtle),
                      ],
                    ),
                  ),
                ),

                // Bottom 4 Action Icons: Photo | Video | Emoji | Music
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: _borderSubtle),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      GestureDetector(
                        onTap: _pickPhoto,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF282240),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF5B4B8A),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.image_outlined,
                            color: Color(0xFFA78BFA),
                            size: 22,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _pickVideo,
                        icon: const Icon(
                          Icons.movie_outlined,
                          color: _textMuted,
                          size: 23,
                        ),
                      ),
                      IconButton(
                        onPressed: () => _showComingSoon('Emoji'),
                        icon: const Icon(
                          Icons.sentiment_satisfied_alt_outlined,
                          color: _textMuted,
                          size: 23,
                        ),
                      ),
                      IconButton(
                        onPressed: _openAddMusicSheet,
                        icon: const Icon(
                          Icons.headphones_rounded,
                          color: _textMuted,
                          size: 23,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddMusicSheet extends StatefulWidget {
  const _AddMusicSheet();

  @override
  State<_AddMusicSheet> createState() => _AddMusicSheetState();
}

class _AddMusicSheetState extends State<_AddMusicSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _tab = 0; // 0 = PlayZone picks, 1 = YouTube
  bool _searching = false;
  List<Map<String, dynamic>> _results = [];
  String? _searchError;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchYouTube() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final list = await ApiClient.searchMomentYouTube(q);
      if (!mounted) return;
      setState(() {
        _results = list;
        _searching = false;
        if (list.isEmpty) {
          _searchError = 'No tracks found. Try another search or link.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searchError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight = _tab == 0
        ? MediaQuery.of(context).size.height * 0.30
        : MediaQuery.of(context).size.height * 0.62;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      height: sheetHeight + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF171424),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF4B4760),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 10, 8),
              child: Row(
                children: [
                  const Text(
                    'Add music',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF9E99B0),
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                height: 42,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF211E30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = 0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _tab == 0
                                ? const Color(0xFF2C283E)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'PlayZone picks',
                            style: TextStyle(
                              color: _tab == 0
                                  ? Colors.white
                                  : const Color(0xFF9E99B0),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _tab = 1),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _tab == 1
                                ? const Color(0xFF2C283E)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'YouTube',
                            style: TextStyle(
                              color: _tab == 1
                                  ? Colors.white
                                  : const Color(0xFF9E99B0),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_tab == 0)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  'No curated tracks yet — try YouTube or ask an admin to add music.',
                  style: TextStyle(
                    color: Color(0xFF9E99B0),
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF211E30),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF322D46)),
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          onSubmitted: (_) => _searchYouTube(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Search YouTube or paste a link',
                            hintStyle: TextStyle(
                              color: Color(0xFF7D7890),
                              fontSize: 13.5,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _searchYouTube,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C5CE6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: _searching
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Search',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _searchError != null && _results.isEmpty
                    ? Center(
                        child: Text(
                          _searchError!,
                          style: const TextStyle(
                            color: Color(0xFF9E99B0),
                            fontSize: 13.5,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          final title = item['title'] as String? ?? '';
                          final channel = item['channel'] as String? ?? '';
                          final thumb = item['thumbnailUrl'] as String? ?? '';
                          return InkWell(
                            onTap: () => Navigator.of(context).pop(item),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1B2C),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFF2D2842),
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      thumb,
                                      width: 82,
                                      height: 52,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 82,
                                        height: 52,
                                        color: const Color(0xFF2A263F),
                                        child: const Icon(
                                          Icons.music_note_rounded,
                                          color: Color(0xFF9E99B0),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          channel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF9E99B0),
                                            fontSize: 12,
                                          ),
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
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  const _DashedRectPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
