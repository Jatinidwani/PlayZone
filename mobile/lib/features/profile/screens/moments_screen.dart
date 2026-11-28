import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';

/// White-themed Moments feed screen for a user's profile.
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
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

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
          'likeCount': (res['likeCount'] as num?)?.toInt() ?? _moments[index]['likeCount'],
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

  void _showMoreMenu(int index) {
    final moment = _moments[index];
    final isAuthor = moment['userId'] == ApiClient.currentUser?.id;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            if (isAuthor)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                title: const Text(
                  'Delete',
                  style: TextStyle(
                    color: Color(0xFFEF4444),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _deleteMoment(index);
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.flag_outlined, color: _inkSecondary),
                title: const Text(
                  'Report Moment',
                  style: TextStyle(color: _inkPrimary, fontWeight: FontWeight.w500),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Moment reported')),
                  );
                },
              ),
            const Divider(height: 1),
            ListTile(
              title: const Center(
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    color: _inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              onTap: () => Navigator.pop(sheetCtx),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMoment(int index) async {
    final moment = _moments[index];
    final id = moment['id'] as String? ?? '';
    if (id.isEmpty) return;

    try {
      await ApiClient.deleteMoment(id);
      if (!mounted) return;
      setState(() {
        _moments.removeAt(index);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Moment deleted')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  void _openCommentsSheet(int index) {
    final controller = TextEditingController();
    bool sending = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final moment = _moments[index];
          final comments =
              (moment['comments'] as List<dynamic>? ?? const [])
                  .cast<Map<String, dynamic>>();
          final momentId = moment['id'] as String? ?? '';

          Future<void> submit() async {
            final text = controller.text.trim();
            if (text.isEmpty || sending) return;
            setSheetState(() => sending = true);
            try {
              final res = await ApiClient.addMomentComment(
                momentId: momentId,
                content: text,
              );
              final newComment = res['comment'] as Map<String, dynamic>;
              final newCount =
                  (res['commentCount'] as num?)?.toInt() ?? (comments.length + 1);
              if (mounted) {
                setState(() {
                  final updated = List<Map<String, dynamic>>.from(comments)
                    ..add(newComment);
                  _moments[index] = {
                    ..._moments[index],
                    'comments': updated,
                    'commentCount': newCount,
                  };
                });
              }
              controller.clear();
              setSheetState(() => sending = false);
            } catch (e) {
              setSheetState(() => sending = false);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.toString().replaceFirst('Exception: ', '')),
                  ),
                );
              }
            }
          }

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
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        Text(
                          'Comments (${comments.length})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: _inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: comments.isEmpty
                        ? const Center(
                            child: Text(
                              'No comments yet. Be the first!',
                              style: TextStyle(color: _inkSecondary),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: comments.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 14),
                            itemBuilder: (_, i) {
                              final c = comments[i];
                              final name = c['authorName'] as String? ?? 'Player';
                              final avatarUrl = c['authorAvatarUrl'] as String?;
                              final text = c['content'] as String? ?? '';
                              final time = _formatTime(c['createdAt'] as String?);
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  PZAvatar(
                                    initials: _initials(name),
                                    avatarUrl: avatarUrl,
                                    size: 34,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: _inkPrimary,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              time,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: _inkSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          text,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: _inkPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                  const Divider(height: 1),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => submit(),
                              decoration: InputDecoration(
                                hintText: 'Write a comment...',
                                hintStyle: const TextStyle(color: _inkSecondary),
                                filled: true,
                                fillColor: const Color(0xFFF1F5F9),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(22),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: sending ? null : submit,
                            icon: sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: _accentIndigo,
                                  ),
                          ),
                        ],
                      ),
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

  String _initials(String name) {
    final cleaned = name.trim();
    if (cleaned.length >= 2) return cleaned.substring(0, 2).toUpperCase();
    return cleaned.isEmpty ? 'PZ' : cleaned.toUpperCase();
  }

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _inkPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(_moments.length),
        ),
        title: const Text(
          'Moments',
          style: TextStyle(
            color: _inkPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          if (widget.isOwnProfile)
            IconButton(
              tooltip: 'New Moment',
              icon: const Icon(Icons.camera_alt_outlined, color: _inkPrimary, size: 24),
              onPressed: _openCreateMoment,
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: _border.withValues(alpha: 0.9)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: const TextStyle(color: _inkSecondary)),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _loadMoments,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _moments.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 56,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No moments yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: _inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.isOwnProfile
                                  ? 'Tap the camera icon on the top right to share your first moment!'
                                  : '${widget.displayName} has not posted any moments yet.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: _inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadMoments,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        itemCount: _moments.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          color: _border.withValues(alpha: 0.7),
                        ),
                        itemBuilder: (_, index) => _buildMomentCard(index),
                      ),
                    ),
    );
  }

  Widget _buildMomentCard(int index) {
    final m = _moments[index];
    final authorName = m['authorName'] as String? ?? widget.displayName;
    final avatarUrl = m['authorAvatarUrl'] as String?;
    final content = (m['content'] as String? ?? '').trim();
    final imageUrl = (m['imageUrl'] as String? ?? '').trim();
    final timeStr = _formatTime(m['createdAt'] as String?);
    final likeCount = (m['likeCount'] as num?)?.toInt() ?? 0;
    final likedByMe = m['likedByMe'] == true;
    final commentCount = (m['commentCount'] as num?)?.toInt() ?? 0;
    final comments = (m['comments'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: avatar + name + time + "..."
          Row(
            children: [
              PZAvatar(
                initials: _initials(authorName),
                avatarUrl: avatarUrl,
                size: 42,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timeStr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz_rounded, color: _inkSecondary),
                onPressed: () => _showMoreMenu(index),
                tooltip: 'More',
              ),
            ],
          ),

          // Text content (first)
          if (content.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              content,
              style: const TextStyle(
                fontSize: 15,
                height: 1.45,
                color: _inkPrimary,
              ),
            ),
          ],

          // Image below text
          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: Image.network(
                  ApiClient.resolveImageUrl(imageUrl),
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    height: 180,
                    color: const Color(0xFFF1F5F9),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: _inkSecondary,
                      size: 36,
                    ),
                  ),
                ),
              ),
            ),
          ],

          // Like & Comment bar below image
          const SizedBox(height: 12),
          Row(
            children: [
              InkWell(
                onTap: () => _toggleLike(index),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        likedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 21,
                        color: likedByMe ? const Color(0xFFEF4444) : _inkSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        likeCount > 0 ? '$likeCount' : 'Like',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: likedByMe ? const Color(0xFFEF4444) : _inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 22),
              InkWell(
                onTap: () => _openCommentsSheet(index),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 20,
                        color: _inkSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        commentCount > 0 ? '$commentCount' : 'Comment',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Inline comment preview if comments exist
          if (comments.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final c in comments.take(2))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 13, color: _inkPrimary),
                          children: [
                            TextSpan(
                              text: '${c['authorName'] ?? 'Player'}: ',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: c['content'] as String? ?? ''),
                          ],
                        ),
                      ),
                    ),
                  if (comments.length > 2)
                    GestureDetector(
                      onTap: () => _openCommentsSheet(index),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'View all ${comments.length} comments',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _accentIndigo,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Screen to create and post a new Moment (text + optional image from Gallery/Camera).
class CreateMomentScreen extends StatefulWidget {
  const CreateMomentScreen({super.key});

  @override
  State<CreateMomentScreen> createState() => _CreateMomentScreenState();
}

class _CreateMomentScreenState extends State<CreateMomentScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  final TextEditingController _textController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  Uint8List? _imageBytes;
  String _mimeType = 'image/jpeg';
  bool _posting = false;

  bool get _canPost =>
      !_posting &&
      (_textController.text.trim().isNotEmpty || _imageBytes != null);

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final lower = file.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _mimeType = mime;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e')),
      );
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _inkPrimary),
              title: const Text(
                'Image',
                style: TextStyle(fontWeight: FontWeight.w600, color: _inkPrimary),
              ),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: _inkPrimary),
              title: const Text(
                'Camera',
                style: TextStyle(fontWeight: FontWeight.w600, color: _inkPrimary),
              ),
              onTap: () {
                Navigator.pop(sheetCtx);
                _pickImage(ImageSource.camera);
              },
            ),
            const Divider(height: 1),
            ListTile(
              title: const Center(
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _inkSecondary,
                  ),
                ),
              ),
              onTap: () => Navigator.pop(sheetCtx),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Future<void> _submitMoment() async {
    if (!_canPost) return;
    setState(() => _posting = true);
    try {
      final created = await ApiClient.createMoment(
        content: _textController.text.trim(),
        imageBytes: _imageBytes,
        mimeType: _mimeType,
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _inkPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Create Moment',
          style: TextStyle(
            color: _inkPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: _canPost ? _submitMoment : null,
              style: TextButton.styleFrom(
                backgroundColor: _canPost ? _accentIndigo : const Color(0xFFE2E8F0),
                foregroundColor: Colors.white,
                disabledForegroundColor: _inkSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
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
                  : const Text(
                      'Post',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: _border.withValues(alpha: 0.9)),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Caption / Moment text input first
            TextField(
              controller: _textController,
              maxLines: 6,
              minLines: 4,
              maxLength: 500,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 16, color: _inkPrimary),
              decoration: const InputDecoration(
                hintText: 'Share what is on your mind...',
                hintStyle: TextStyle(color: _inkSecondary, fontSize: 15.5),
                border: InputBorder.none,
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),

            // "+" Image picker box below text
            if (_imageBytes == null)
              InkWell(
                onTap: _showImageSourceSheet,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _border, width: 1.5),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.add_rounded,
                      size: 38,
                      color: _inkSecondary,
                    ),
                  ),
                ),
              )
            else
              Stack(
                children: [
                  GestureDetector(
                    onTap: _showImageSourceSheet,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        _imageBytes!,
                        width: 150,
                        height: 150,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: GestureDetector(
                      onTap: () => setState(() => _imageBytes = null),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
