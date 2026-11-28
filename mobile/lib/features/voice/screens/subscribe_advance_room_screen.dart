import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';
import 'choose_advance_id_screen.dart';

/// Screen to subscribe/purchase a permanent Advance Voice Room for 1899 Gold.
class SubscribeAdvanceRoomScreen extends StatefulWidget {
  const SubscribeAdvanceRoomScreen({super.key});

  @override
  State<SubscribeAdvanceRoomScreen> createState() =>
      _SubscribeAdvanceRoomScreenState();
}

class _SubscribeAdvanceRoomScreenState
    extends State<SubscribeAdvanceRoomScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _accentIndigo = Color(0xFF4F46E5);

  bool _showNotEnough = false;

  Future<void> _onTapPurchase() async {
    final coins = ApiClient.currentUser?.coins ?? 0;
    if (coins < 1899) {
      setState(() => _showNotEnough = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gold Not Enough'),
          duration: Duration(seconds: 2),
        ),
      );
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showNotEnough = false);
      });
      return;
    }

    final purchasedRoom =
        await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => const ChooseAdvanceIdScreen(),
      ),
    );
    if (purchasedRoom != null && mounted) {
      Navigator.of(context).pop(purchasedRoom);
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
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 30,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Main Heading
                    const Text(
                      'Subscribe Advance Voice Room',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: _inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Subtitle
                    const Text(
                      'Advance Voice Room has more features that can help the owner run it better',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: _inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Feature highlights
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Column(
                        children: [
                          _FeatureRow(
                            icon: Icons.badge_outlined,
                            text: 'Permanent 7-digit custom Room ID',
                          ),
                          SizedBox(height: 12),
                          _FeatureRow(
                            icon: Icons.all_inclusive_rounded,
                            text: 'Room stays yours even after exiting',
                          ),
                          SizedBox(height: 12),
                          _FeatureRow(
                            icon: Icons.admin_panel_settings_outlined,
                            text: 'Advanced owner controls & priority perks',
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    if (_showNotEnough)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Gold Not Enough',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Full-Width 1899 Gold Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: GestureDetector(
                        onTap: _onTapPurchase,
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
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.monetization_on_rounded,
                                size: 20,
                                color: Color(0xFFFDE68A),
                              ),
                              SizedBox(width: 8),
                              Text(
                                '1899 Gold',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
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

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF4F46E5)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}
