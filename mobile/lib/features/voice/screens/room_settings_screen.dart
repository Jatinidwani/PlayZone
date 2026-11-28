import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_colors.dart';
import 'room_admins_screen.dart';
import 'room_background_screen.dart';

/// Room Settings screen opened from the Owner's Room Info sheet.
class RoomSettingsScreen extends StatefulWidget {
  const RoomSettingsScreen({
    super.key,
    required this.roomId,
    this.isAdvance = false,
    required this.initialTitle,
    this.initialCoverUrl = '',
    this.initialBackgroundKey = 'brief',
    required this.initialAnnouncement,
    required this.initialCategory,
    required this.initialBanTextChat,
    required this.initialIsPrivate,
    required this.onSettingsChanged,
  });

  final String? roomId;
  final bool isAdvance;
  final String initialTitle;
  final String initialCoverUrl;
  final String initialBackgroundKey;
  final String initialAnnouncement;
  final String initialCategory;
  final bool initialBanTextChat;
  final bool initialIsPrivate;
  final void Function({
    required String title,
    required String coverUrl,
    required String backgroundKey,
    required String announcement,
    required String category,
    required bool banTextChat,
    required bool isPrivate,
  }) onSettingsChanged;

  @override
  State<RoomSettingsScreen> createState() => _RoomSettingsScreenState();
}

class _RoomSettingsScreenState extends State<RoomSettingsScreen> {
  late String _title = widget.initialTitle;
  late String _coverUrl = widget.initialCoverUrl;
  late String _backgroundKey = widget.initialBackgroundKey;
  late String _announcement = widget.initialAnnouncement;
  late String _category = widget.initialCategory;
  late bool _banTextChat = widget.initialBanTextChat;
  late bool _isPrivate = widget.initialIsPrivate;
  final ImagePicker _picker = ImagePicker();
  bool _saving = false;

  static const _tags = ['Gaming', 'Chill', 'Music', 'Friends'];

  Future<void> _pickAndUploadCover() async {
    if (widget.roomId == null) return;
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 720,
        maxHeight: 720,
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
      setState(() => _saving = true);
      final url = await ApiClient.uploadRoomCover(
        roomId: widget.roomId!,
        bytes: bytes,
        mimeType: mime,
      );
      if (!mounted) return;
      setState(() => _coverUrl = url);
      widget.onSettingsChanged(
        title: _title,
        coverUrl: _coverUrl,
        backgroundKey: _backgroundKey,
        announcement: _announcement,
        category: _category,
        banTextChat: _banTextChat,
        isPrivate: _isPrivate,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Room cover updated!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save({
    String? title,
    String? announcement,
    String? category,
    bool? banTextChat,
    bool? isPrivate,
    String? pin,
  }) async {
    setState(() => _saving = true);
    try {
      if (widget.roomId != null) {
        await ApiClient.updateVoiceRoomSettings(
          roomId: widget.roomId!,
          title: title,
          announcement: announcement,
          category: category,
          banTextChat: banTextChat,
          isPrivate: isPrivate,
          pin: pin,
        );
      }
      if (!mounted) return;
      setState(() {
        if (title != null) _title = title;
        if (announcement != null) _announcement = announcement;
        if (category != null) _category = category;
        if (banTextChat != null) _banTextChat = banTextChat;
        if (isPrivate != null) _isPrivate = isPrivate;
      });
      widget.onSettingsChanged(
        title: _title,
        coverUrl: _coverUrl,
        backgroundKey: _backgroundKey,
        announcement: _announcement,
        category: _category,
        banTextChat: _banTextChat,
        isPrivate: _isPrivate,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editTitleDialog() async {
    final ctrl = TextEditingController(text: _title);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Room Title',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Enter room title',
            hintStyle: TextStyle(color: AppColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (res != null && res.length >= 2) {
      await _save(title: res);
    }
  }

  Future<void> _editAnnouncementDialog() async {
    final ctrl = TextEditingController(text: _announcement);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Announcement',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Write room announcement...',
            hintStyle: TextStyle(color: AppColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (res != null) {
      await _save(announcement: res);
    }
  }

  Future<void> _pickTagSheet() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Room Tag',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ..._tags.map(
              (tag) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tag,
                  style: TextStyle(
                    color: tag == _category
                        ? AppColors.primary
                        : AppColors.textPrimary,
                    fontWeight:
                        tag == _category ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                trailing: tag == _category
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, tag),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null && chosen != _category) {
      await _save(category: chosen);
    }
  }

  Future<void> _togglePassword(bool nextVal) async {
    if (!nextVal) {
      await _save(isPrivate: false);
      return;
    }
    final ctrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Set Room Password',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Enter 4+ digit PIN',
            hintStyle: TextStyle(color: AppColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
    if (pin != null && pin.length >= 4) {
      await _save(isPrivate: true, pin: pin);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.chevron_left_rounded,
            color: AppColors.textPrimary,
            size: 30,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _SettingsGroup(
            children: [
              _SettingsNavTile(
                label: 'Title',
                value: _title,
                onTap: _editTitleDialog,
              ),
              if (widget.isAdvance)
                _SettingsNavTile(
                  label: 'Cover',
                  value: _coverUrl.isNotEmpty ? 'Uploaded' : 'Change',
                  onTap: _pickAndUploadCover,
                ),
              _SettingsNavTile(
                label: 'Announcement',
                value: '',
                onTap: _editAnnouncementDialog,
              ),
              _SettingsNavTile(
                label: 'Room Mode',
                value: 'Normal',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Room Mode coming soon!')),
                  );
                },
              ),
              _SettingsNavTile(
                label: 'Room Tag',
                value: _category,
                onTap: _pickTagSheet,
              ),
              _SettingsNavTile(
                label: 'Room Background',
                value: _backgroundKey == 'night_penthouse'
                    ? 'Night Penthouse'
                    : 'Brief',
                onTap: () async {
                  final picked = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => RoomBackgroundScreen(
                        roomId: widget.roomId,
                        initialKey: _backgroundKey,
                      ),
                    ),
                  );
                  if (picked != null && mounted) {
                    setState(() => _backgroundKey = picked);
                    widget.onSettingsChanged(
                      title: _title,
                      coverUrl: _coverUrl,
                      backgroundKey: _backgroundKey,
                      announcement: _announcement,
                      category: _category,
                      banTextChat: _banTextChat,
                      isPrivate: _isPrivate,
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsNavTile(
                label: 'Partner Seat',
                value: 'Disabled',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Partner Seat coming soon!')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsSwitchTile(
                label: 'Ban Text Chatting',
                value: _banTextChat,
                onChanged: (val) => _save(banTextChat: val),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SettingsGroup(
            children: [
              _SettingsSwitchTile(
                label: 'Password',
                value: _isPrivate,
                onChanged: _togglePassword,
              ),
            ],
          ),
          if (widget.isAdvance) ...[
            const SizedBox(height: 10),
            _SettingsGroup(
              children: [
                _SettingsNavTile(
                  label: 'Admin',
                  value: '',
                  onTap: () {
                    if (widget.roomId == null) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RoomAdminsScreen(
                          roomId: widget.roomId!,
                          isOwner: true,
                        ),
                      ),
                    );
                  },
                ),
                _SettingsNavTile(
                  label: 'Blocklist',
                  value: '',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Blocklist coming soon!')),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(
                height: 1,
                indent: 16,
                color: AppColors.border.withValues(alpha: 0.45),
              ),
          ],
        ],
      ),
    );
  }
}

class _SettingsNavTile extends StatelessWidget {
  const _SettingsNavTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            if (value.isNotEmpty) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          Switch(
            value: value,
            activeThumbColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
