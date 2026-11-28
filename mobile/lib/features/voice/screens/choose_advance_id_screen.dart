import 'package:material_ui/material_ui.dart';

import '../../../core/services/api_client.dart';

/// Choose one of 6 random 7-digit Room IDs (with 100 Gold refresh) and buy for 1899 Gold.
class ChooseAdvanceIdScreen extends StatefulWidget {
  const ChooseAdvanceIdScreen({super.key});

  @override
  State<ChooseAdvanceIdScreen> createState() => _ChooseAdvanceIdScreenState();
}

class _ChooseAdvanceIdScreenState extends State<ChooseAdvanceIdScreen> {
  static const _inkPrimary = Color(0xFF0F172A);
  static const _inkSecondary = Color(0xFF64748B);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentIndigo = Color(0xFF4F46E5);

  List<String> _ids = [];
  String? _selectedId;
  bool _loadingIds = true;
  bool _purchasing = false;

  @override
  void initState() {
    super.initState();
    _loadIds(chargeFee: false);
  }

  Future<void> _loadIds({required bool chargeFee}) async {
    if (chargeFee && (ApiClient.currentUser?.coins ?? 0) < 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gold Not Enough')),
      );
      return;
    }
    setState(() => _loadingIds = true);
    try {
      final list = await ApiClient.refreshAdvanceRoomIds(chargeFee: chargeFee);
      if (!mounted) return;
      setState(() {
        _ids = list;
        _selectedId = list.isNotEmpty ? list.first : null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _loadingIds = false);
    }
  }

  Future<void> _purchase() async {
    if (_selectedId == null) return;
    if ((ApiClient.currentUser?.coins ?? 0) < 1899) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gold Not Enough')),
      );
      return;
    }

    setState(() => _purchasing = true);
    try {
      final room = await ApiClient.purchaseAdvanceRoom(_selectedId!);
      if (!mounted) return;
      Navigator.of(context).pop(room);
    } catch (e) {
      if (!mounted) return;
      setState(() => _purchasing = false);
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
                  children: [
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
                        const Text(
                          'Choose Your Room ID',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: _inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      'Select a permanent 7-digit Room ID',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 6 Random IDs centered near top-middle
                    if (_loadingIds)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: CircularProgressIndicator(color: _accentIndigo),
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _ids.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 2.8,
                        ),
                        itemBuilder: (context, index) {
                          final id = _ids[index];
                          final selected = id == _selectedId;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedId = id),
                            child: Container(
                              decoration: BoxDecoration(
                                color: selected ? _accentIndigo : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      selected ? _accentIndigo : _cardBorder,
                                  width: selected ? 2 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  id,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                    color:
                                        selected ? Colors.white : _inkPrimary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                    const SizedBox(height: 20),

                    // Refresh ID Number (100 Gold)
                    OutlinedButton.icon(
                      onPressed:
                          _loadingIds ? null : () => _loadIds(chargeFee: true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accentIndigo,
                        side: const BorderSide(color: _accentIndigo),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text(
                        'Refresh ID Number (100 Gold)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Bottom Full-Width 1899 Gold Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: GestureDetector(
                        onTap: _purchasing || _selectedId == null
                            ? null
                            : _purchase,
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
                            child: _purchasing
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Row(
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
