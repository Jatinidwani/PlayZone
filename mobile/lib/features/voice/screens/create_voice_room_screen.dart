import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import 'set_room_password_screen.dart';

/// Full-screen "Create voice room" flow in PlayZone's white-fade theme.
class CreateVoiceRoomScreen extends StatefulWidget {
  const CreateVoiceRoomScreen({super.key});

  @override
  State<CreateVoiceRoomScreen> createState() => _CreateVoiceRoomScreenState();
}

class _CreateVoiceRoomScreenState extends State<CreateVoiceRoomScreen> {
  final TextEditingController _titleCtrl = TextEditingController();
  String _selectedMode = 'Normal';
  String _selectedTag = 'Friends';
  bool _hasPassword = false;
  String? _pin;
  String? _titleError;
  bool _isCreating = false;

  static const _modes = ['Normal', 'Auction', 'Video', 'Games'];
  static const _tags = ['Friends', 'Music', 'Games', 'Chats'];

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _onTogglePassword(bool value) async {
    if (!value) {
      setState(() {
        _hasPassword = false;
        _pin = null;
      });
      return;
    }

    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const SetRoomPasswordScreen(),
      ),
    );
    if (!mounted) return;
    if (result != null && result.length == 4) {
      setState(() {
        _hasPassword = true;
        _pin = result;
      });
    } else {
      setState(() {
        _hasPassword = false;
        _pin = null;
      });
    }
  }

  Future<void> _confirmCreate() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Voice room title cannot be empty');
      return;
    }
    setState(() {
      _titleError = null;
      _isCreating = true;
    });

    try {
      final created = await ApiClient.createVoiceRoom(
        title: title,
        category: _selectedTag,
        isPrivate: _hasPassword,
        pin: _hasPassword ? _pin : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCreating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Heading
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            size: 30,
                            color: _inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Create voice room',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Full-width Room Title Box
                            const Text(
                              'Room Title',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _titleError != null
                                      ? const Color(0xFFEF4444)
                                      : _cardBorder,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _titleCtrl,
                                onChanged: (_) {
                                  if (_titleError != null) {
                                    setState(() => _titleError = null);
                                  }
                                },
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: _inkPrimary,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'Enter room title...',
                                  hintStyle: TextStyle(
                                    fontSize: 14,
                                    color: _inkSecondary,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                            if (_titleError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _titleError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),

                            // Room Mode
                            const Text(
                              'Room Mode',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: _modes.map((mode) {
                                final selected = mode == _selectedMode;
                                return GestureDetector(
                                  onTap: () {
                                    if (mode != 'Normal') {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text('$mode — Coming soon!'),
                                          duration: const Duration(
                                            milliseconds: 1200,
                                          ),
                                        ),
                                      );
                                      return;
                                    }
                                    setState(() => _selectedMode = mode);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? _accentIndigo
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: selected
                                            ? _accentIndigo
                                            : _cardBorder,
                                      ),
                                    ),
                                    child: Text(
                                      mode,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : _inkPrimary,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 24),

                            // Room Tag
                            const Text(
                              'Room Tag',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: _tags.map((tag) {
                                final selected = tag == _selectedTag;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedTag = tag),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? _accentIndigo
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: selected
                                            ? _accentIndigo
                                            : _cardBorder,
                                      ),
                                    ),
                                    child: Text(
                                      tag,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : _inkPrimary,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 26),

                            // Password Toggle
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: _cardBorder),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.lock_outline_rounded,
                                    size: 20,
                                    color: _accentIndigo,
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Password',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _inkPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Switch(
                                    value: _hasPassword,
                                    activeThumbColor: _accentIndigo,
                                    onChanged: _onTogglePassword,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Full-width Bottom Confirm Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: GestureDetector(
                        onTap: _isCreating ? null : _confirmCreate,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF6D28D9), Color(0xFF2563EB)],
                            ),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                color: _accentIndigo.withValues(alpha: 0.28),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Center(
                            child: _isCreating
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text(
                                    'Confirm',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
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
