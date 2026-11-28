import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';

/// Edit Profile screen opened from ProfileViewScreen's top-right Settings icon.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.initialName,
    required this.initialBio,
  });

  final String initialName;
  final String initialBio;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  late String _nickname =
      ApiClient.currentUser?.displayName ?? widget.initialName;
  late String _signature = ApiClient.currentUser?.signature ??
      (widget.initialBio == 'This user has not set a signature yet.'
          ? ''
          : widget.initialBio);
  late String _gender = ApiClient.currentUser?.gender ?? '';
  late String _birthday = ApiClient.currentUser?.birthday ?? '';
  late String? _avatarUrl = ApiClient.currentUser?.avatarUrl;
  bool _saving = false;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  void _popWithResult() {
    Navigator.of(context).pop((_nickname, _signature));
  }

  Future<void> _saveField({
    String? displayName,
    String? signature,
    String? gender,
    String? birthday,
  }) async {
    final nextName = displayName ?? _nickname;
    final nextSig = signature ?? _signature;
    final nextGender = gender ?? _gender;
    final nextBirthday = birthday ?? _birthday;

    if (ApiClient.currentUser == null) {
      setState(() {
        _nickname = nextName;
        _signature = nextSig;
        _gender = nextGender;
        _birthday = nextBirthday;
      });
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiClient.updateProfile(
        displayName: nextName,
        signature: nextSig,
        gender: gender,
        birthday: birthday,
      );
      if (!mounted) return;
      setState(() {
        _nickname = ApiClient.currentUser?.displayName ?? nextName;
        _signature = ApiClient.currentUser?.signature ?? nextSig;
        _gender = ApiClient.currentUser?.gender ?? nextGender;
        _birthday = ApiClient.currentUser?.birthday ?? nextBirthday;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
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
      final newUrl = await ApiClient.uploadAvatar(
        bytes: bytes,
        mimeType: mime,
      );
      if (!mounted) return;
      setState(() => _avatarUrl = newUrl);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avatar updated!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update avatar: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showAvatarSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _pickAndUploadAvatar(ImageSource.camera);
                  },
                  child: const SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: Center(
                      child: Text(
                        'Camera',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: _cardBorder),
                InkWell(
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _pickAndUploadAvatar(ImageSource.gallery);
                  },
                  child: const SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: Center(
                      child: Text(
                        'Album',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => Navigator.pop(sheetCtx),
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Center(
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openNicknamePage() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _EditTextSubPage(
          title: 'Nickname',
          initialValue: _nickname,
          hint: 'Enter nickname',
          maxLines: 1,
          allowEmpty: false,
        ),
      ),
    );
    if (result != null && result.trim().isNotEmpty) {
      await _saveField(displayName: result.trim());
    }
  }

  Future<void> _openSignaturePage() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _EditTextSubPage(
          title: 'Signature',
          initialValue: _signature,
          hint: 'Say something!',
          maxLines: 5,
          allowEmpty: true,
        ),
      ),
    );
    if (result != null) {
      await _saveField(signature: result.trim());
    }
  }

  void _showGenderSheet() {
    String selected = _gender == 'Female' ? 'Female' : 'Male';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _cardBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Gender',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final option in const ['Male', 'Female']) ...[
                      GestureDetector(
                        onTap: () => setSheetState(() => selected = option),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: selected == option
                                ? const Color(0xFFEEF2FF)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected == option
                                  ? _accentIndigo
                                  : _cardBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                option,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: selected == option
                                      ? _accentIndigo
                                      : _inkPrimary,
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                selected == option
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected == option
                                    ? _accentIndigo
                                    : _inkSecondary,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _saveField(gender: selected);
                      },
                      child: Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _accentIndigo,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Center(
                          child: Text(
                            'Confirm',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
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

  void _showBirthdaySheet() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final maxYear = DateTime.now().year;
    final years = List<int>.generate(maxYear - 1950 + 1, (i) => 1950 + i);

    int day = 13;
    int month = 11;
    int year = 2003;
    final parts = _birthday.split('/');
    if (parts.length == 3) {
      year = int.tryParse(parts[0]) ?? year;
      month = int.tryParse(parts[1]) ?? month;
      day = int.tryParse(parts[2]) ?? day;
    }
    year = year.clamp(1950, maxYear);
    month = month.clamp(1, 12);
    day = day.clamp(1, 31);

    final dayCtrl = FixedExtentScrollController(initialItem: day - 1);
    final monthCtrl = FixedExtentScrollController(initialItem: month - 1);
    final yearCtrl = FixedExtentScrollController(
      initialItem: years.indexOf(year).clamp(0, years.length - 1),
    );

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: SizedBox(
            height: 280,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(sheetCtx),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0EA5E9),
                          ),
                        ),
                      ),
                      const Text(
                        'Date',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          final formatted =
                              '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';
                          Navigator.pop(sheetCtx);
                          _saveField(birthday: formatted);
                        },
                        child: const Text(
                          'Confirm',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0EA5E9),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: _cardBorder),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: dayCtrl,
                          itemExtent: 38,
                          onSelectedItemChanged: (i) => day = i + 1,
                          children: List.generate(
                            31,
                            (i) => Center(
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: _inkPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: CupertinoPicker(
                          scrollController: monthCtrl,
                          itemExtent: 38,
                          onSelectedItemChanged: (i) => month = i + 1,
                          children: months
                              .map(
                                (m) => Center(
                                  child: Text(
                                    m,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: yearCtrl,
                          itemExtent: 38,
                          onSelectedItemChanged: (i) => year = years[i],
                          children: years
                              .map(
                                (y) => Center(
                                  child: Text(
                                    '$y',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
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
  }

  @override
  Widget build(BuildContext context) {
    final publicId = ApiClient.currentUser?.publicId ?? '';
    final initials = _nickname.length >= 2
        ? _nickname.substring(0, 2).toUpperCase()
        : 'PZ';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _popWithResult();
      },
      child: Scaffold(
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
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _popWithResult,
                        icon: const Icon(
                          Icons.chevron_left_rounded,
                          size: 30,
                          color: _inkPrimary,
                        ),
                      ),
                      const Text(
                        'Edit Profile',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: _inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (_saving)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _accentIndigo,
                          ),
                        ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _ProfileGroupCard(
                        children: [
                          _EditRowTile(
                            label: 'Avatar',
                            trailing: PZAvatar(
                              initials: initials,
                              avatarUrl: _avatarUrl,
                              size: 36,
                              isOnline: false,
                            ),
                            showArrow: true,
                            onTap: _showAvatarSheet,
                          ),
                          _EditRowTile(
                            label: 'Nickname',
                            value: _nickname,
                            showArrow: true,
                            onTap: _openNicknamePage,
                          ),
                          _EditRowTile(
                            label: 'User ID',
                            value: publicId,
                            showArrow: false,
                            onTap: null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _ProfileGroupCard(
                        children: [
                          _EditRowTile(
                            label: 'Gender',
                            value: _gender.isEmpty ? 'Not set' : _gender,
                            showArrow: true,
                            onTap: _showGenderSheet,
                          ),
                          _EditRowTile(
                            label: 'Birthday',
                            value: _birthday.isEmpty ? 'Not set' : _birthday,
                            showArrow: true,
                            onTap: _showBirthdaySheet,
                          ),
                          _EditRowTile(
                            label: 'Region',
                            value: '🇮🇳 India',
                            showArrow: true,
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Region coming soon!'),
                                ),
                              );
                            },
                          ),
                          _EditRowTile(
                            label: 'Signature',
                            value: _signature,
                            showArrow: true,
                            onTap: _openSignaturePage,
                          ),
                        ],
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

class _ProfileGroupCard extends StatelessWidget {
  const _ProfileGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              const Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: Color(0xFFE2E8F0),
              ),
          ],
        ],
      ),
    );
  }
}

class _EditRowTile extends StatelessWidget {
  const _EditRowTile({
    required this.label,
    this.value,
    this.trailing,
    this.showArrow = true,
    this.onTap,
  });

  final String label;
  final String? value;
  final Widget? trailing;
  final bool showArrow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: trailing ??
                    Text(
                      value ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF64748B),
                      ),
                    ),
              ),
            ),
            if (showArrow) ...[
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFF94A3B8),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditTextSubPage extends StatefulWidget {
  const _EditTextSubPage({
    required this.title,
    required this.initialValue,
    required this.hint,
    required this.maxLines,
    required this.allowEmpty,
  });

  final String title;
  final String initialValue;
  final String hint;
  final int maxLines;
  final bool allowEmpty;

  @override
  State<_EditTextSubPage> createState() => _EditTextSubPageState();
}

class _EditTextSubPageState extends State<_EditTextSubPage> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 30,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        final text = _ctrl.text.trim();
                        if (!widget.allowEmpty && text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Nickname cannot be empty'),
                            ),
                          );
                          return;
                        }
                        Navigator.of(context).pop(text);
                      },
                      child: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xFFE2E8F0)),
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: widget.maxLines > 1
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        autofocus: true,
                        maxLines: widget.maxLines,
                        minLines: widget.maxLines > 1 ? 3 : 1,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: widget.hint,
                          hintStyle: const TextStyle(
                            color: Color(0xFF94A3B8),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_ctrl.text.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _ctrl.clear()),
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFCBD5E1),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
