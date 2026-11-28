import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen 4-digit numeric PIN setup screen (auto-returns on 4th digit).
class SetRoomPasswordScreen extends StatefulWidget {
  const SetRoomPasswordScreen({super.key});

  @override
  State<SetRoomPasswordScreen> createState() => _SetRoomPasswordScreenState();
}

class _SetRoomPasswordScreenState extends State<SetRoomPasswordScreen> {
  final TextEditingController _pinCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _completed = false;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {});
    if (value.length == 4 && !_completed) {
      _completed = true;
      Future.delayed(const Duration(milliseconds: 120), () {
        if (mounted) {
          Navigator.of(context).pop(value);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pin = _pinCtrl.text;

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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Back + Left-Aligned Heading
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
                          'Set New Password',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(flex: 2),

                    // Center Label + 4 PIN Boxes
                    Center(
                      child: Column(
                        children: [
                          const Text(
                            'Enter password',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 24),
                          GestureDetector(
                            onTap: () => _focusNode.requestFocus(),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Hidden numeric-only TextField
                                Opacity(
                                  opacity: 0.0,
                                  child: SizedBox(
                                    width: 240,
                                    height: 60,
                                    child: TextField(
                                      controller: _pinCtrl,
                                      focusNode: _focusNode,
                                      keyboardType: TextInputType.number,
                                      autofocus: true,
                                      maxLength: 4,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(4),
                                      ],
                                      onChanged: _onChanged,
                                      decoration: const InputDecoration(
                                        counterText: '',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(4, (i) {
                                    final filled = i < pin.length;
                                    final active = i == pin.length;
                                    return Container(
                                      width: 54,
                                      height: 58,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: active || filled
                                              ? _accentIndigo
                                              : _cardBorder,
                                          width: active ? 2 : 1.3,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.04),
                                            blurRadius: 10,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Text(
                                          filled ? pin[i] : '',
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            color: _inkPrimary,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(flex: 3),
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
