import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import '../../../core/widgets/pz_avatar.dart';

/// Dark-themed Edit Profile screen opened by tapping the profile photo or
/// its attached camera badge on UserProfileScreen.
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
  static const _bgDark = Color(0xFF0E0C1A);
  static const _inputBg = Color(0xFF1B1829);
  static const _borderSubtle = Color(0xFF28233A);
  static const _textMuted = Color(0xFF9E99B0);

  static const List<String> _countries = [
    '🇮🇳 India',
    '🇺🇸 United States',
    '🇬🇧 United Kingdom',
    '🇦🇪 UAE',
    '🇨🇦 Canada',
    '🇦🇺 Australia',
    '🇸🇬 Singapore',
    '🇩🇪 Germany',
  ];

  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _ageCtrl;

  late String _gender;
  late String _country;
  late String? _avatarUrl;
  Uint8List? _pickedAvatarBytes;
  String _pickedAvatarMime = 'image/jpeg';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final me = ApiClient.currentUser;
    _nameCtrl = TextEditingController(text: me?.displayName ?? widget.initialName);

    final rawBio = me?.signature ?? widget.initialBio;
    _bioCtrl = TextEditingController(
      text: rawBio == 'This user has not set a signature yet.' ? '' : rawBio,
    );

    _ageCtrl = TextEditingController(text: _extractAge(me?.birthday ?? ''));
    _gender = _normalizeGender(me?.gender ?? '');
    final rawRegion = (me?.region ?? '').trim();
    _country = _countries.contains(rawRegion) ? rawRegion : _countries.first;
    _avatarUrl = me?.avatarUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _ageCtrl.dispose();
    super.dispose();
  }

  String _extractAge(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return '';
    final asInt = int.tryParse(cleaned);
    if (asInt != null && asInt > 0) return '$asInt';
    final dt = DateTime.tryParse(cleaned);
    if (dt == null) return '';
    final now = DateTime.now();
    int age = now.year - dt.year;
    if (now.month < dt.month || (now.month == dt.month && now.day < dt.day)) {
      age--;
    }
    return age > 0 ? '$age' : '';
  }

  String _normalizeGender(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'male' || lower == 'm') return 'Male';
    if (lower == 'female' || lower == 'f') return 'Female';
    if (lower == 'other') return 'Other';
    return 'Male';
  }

  Future<void> _pickAvatar() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 900,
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
        _pickedAvatarBytes = bytes;
        _pickedAvatarMime = mime;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e')),
      );
    }
  }

  Future<void> _saveAll() async {
    final name = _nameCtrl.text.trim();
    final bio = _bioCtrl.text.trim();
    final ageText = _ageCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name cannot be empty')),
      );
      return;
    }
    if (ageText.isNotEmpty) {
      final ageNum = int.tryParse(ageText);
      if (ageNum == null || ageNum < 13 || ageNum > 110) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid age (13-110)')),
        );
        return;
      }
    }

    if (_saving) return;
    setState(() => _saving = true);

    try {
      if (_pickedAvatarBytes != null) {
        _avatarUrl = await ApiClient.uploadAvatar(
          bytes: _pickedAvatarBytes!,
          mimeType: _pickedAvatarMime,
        );
      }

      await ApiClient.updateProfile(
        displayName: name,
        signature: bio,
        gender: _gender,
        birthday: ageText,
        region: _country,
      );

      if (!mounted) return;
      Navigator.of(context).pop((name, bio));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : widget.initialName;
    final initials = displayName.length >= 2
        ? displayName.substring(0, 2).toUpperCase()
        : 'PZ';

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                // Top Header Bar: < | Edit Profile | Save
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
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
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Text(
                          'Edit Profile',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _saving ? null : _saveAll,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF9370F8),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save',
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

                // Scrollable Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Centered Avatar + Purple Camera Badge
                        Center(
                          child: GestureDetector(
                            onTap: _pickAvatar,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                if (_pickedAvatarBytes != null)
                                  ClipOval(
                                    child: Image.memory(
                                      _pickedAvatarBytes!,
                                      width: 92,
                                      height: 92,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                else
                                  PZAvatar(
                                    avatarUrl: _avatarUrl,
                                    initials: initials,
                                    size: 92,
                                  ),
                                Positioned(
                                  right: -2,
                                  bottom: 0,
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF9370F8),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _bgDark,
                                        width: 2.2,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      color: Colors.white,
                                      size: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Name
                        const Text(
                          'Name',
                          style: TextStyle(
                            color: Color(0xFFC7C2D6),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: _inputBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderSubtle),
                          ),
                          child: TextField(
                            controller: _nameCtrl,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Your name',
                              hintStyle: TextStyle(color: _textMuted),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Bio
                        const Text(
                          'Bio',
                          style: TextStyle(
                            color: Color(0xFFC7C2D6),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: _inputBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderSubtle),
                          ),
                          child: TextField(
                            controller: _bioCtrl,
                            maxLength: 100,
                            minLines: 3,
                            maxLines: 4,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Say something about you',
                              hintStyle: TextStyle(
                                color: Color(0xFF7D7890),
                                fontSize: 14.5,
                              ),
                              counterText: '',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.all(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${_bioCtrl.text.length}/100',
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Gender
                        const Row(
                          children: [
                            Text(
                              'Gender',
                              style: TextStyle(
                                color: Color(0xFFC7C2D6),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'locked for 48 hours after a change',
                              style: TextStyle(
                                color: Color(0xFF7D7890),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: ['Male', 'Female', 'Other'].map((g) {
                            final selected = _gender == g;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: g == 'Other' ? 0 : 10,
                                ),
                                child: GestureDetector(
                                  onTap: () => setState(() => _gender = g),
                                  child: Container(
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFF282044)
                                          : _inputBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selected
                                            ? const Color(0xFF8B63F6)
                                            : _borderSubtle,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      g,
                                      style: TextStyle(
                                        color: selected
                                            ? Colors.white
                                            : const Color(0xFFC7C2D6),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),

                        // Age + Country Row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Age',
                                    style: TextStyle(
                                      color: Color(0xFFC7C2D6),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'only you · locked 48 hours after a change',
                                    style: TextStyle(
                                      color: Color(0xFF7D7890),
                                      fontSize: 11,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: _inputBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _borderSubtle),
                                    ),
                                    child: TextField(
                                      controller: _ageCtrl,
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '22',
                                        hintStyle: TextStyle(
                                          color: Color(0xFF7D7890),
                                        ),
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Country',
                                    style: TextStyle(
                                      color: Color(0xFFC7C2D6),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 36),
                                  Container(
                                    height: 48,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _inputBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _borderSubtle),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: _country,
                                        isExpanded: true,
                                        dropdownColor: const Color(0xFF1F1C2E),
                                        icon: const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: _textMuted,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        items: _countries
                                            .map(
                                              (c) => DropdownMenuItem<String>(
                                                value: c,
                                                child: Text(c),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) {
                                          if (val != null) {
                                            setState(() => _country = val);
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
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
}
