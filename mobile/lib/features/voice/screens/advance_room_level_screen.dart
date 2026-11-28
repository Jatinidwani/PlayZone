import 'package:material_ui/material_ui.dart';

/// "Levels of Advanced Voice Room" screen with Tasks Today & Level Explanation tabs.
class AdvanceRoomLevelScreen extends StatefulWidget {
  const AdvanceRoomLevelScreen({
    super.key,
    required this.roomTitle,
    this.expToday = 0,
    this.totalExp = 0,
  });

  final String roomTitle;
  final int expToday;
  final int totalExp;

  static const levelThresholds = [
    0,
    8000,
    30000,
    100000,
    300000,
    800000,
    2000000,
    4800000,
    11000000,
    24000000,
  ];

  static int levelForExp(int totalExp) {
    var lv = 1;
    for (var i = 0; i < levelThresholds.length; i++) {
      if (totalExp >= levelThresholds[i]) lv = i + 1;
    }
    return lv.clamp(1, 10);
  }

  @override
  State<AdvanceRoomLevelScreen> createState() => _AdvanceRoomLevelScreenState();
}

class _AdvanceRoomLevelScreenState extends State<AdvanceRoomLevelScreen> {
  int _tabIndex = 0;

  static const _inkPrimary = Color(0xFF0F172A);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _accentBlue = Color(0xFF0EA5E9);

  static const _levelThresholds = AdvanceRoomLevelScreen.levelThresholds;

  static const _rows = [
    (1, '-', '1k', '3', '-', '2', '-', false),
    (2, '8k', '2k', '4', '-', '2', 'Club', false),
    (3, '30k', '3k', '5', '-', '2', '-', false),
    (4, '100k', '5k', '6', '-', '2', 'Diamond Party', false),
    (5, '300k', '7k', '7', '1', '3', '-', false),
    (6, '800k', '10k', '8', '1', '3', 'Stars of a\ndifferent world', false),
    (7, '2000k', '20k', '9', '1', '4', '-', true),
    (8, '4800k', '30k', '10', '2', '4', 'Future City', true),
    (9, '11000k', '40k', '12', '2', '5', '-', true),
    (10, '24000k', '50k', '15', '2', '5', 'Custom\nbackground', true),
  ];

  int get _currentLevel {
    var lv = 1;
    for (var i = 0; i < _levelThresholds.length; i++) {
      if (widget.totalExp >= _levelThresholds[i]) lv = i + 1;
    }
    return lv.clamp(1, 10);
  }

  @override
  Widget build(BuildContext context) {
    final level = _currentLevel;
    final nextIdx = level < 10 ? level : 9;
    final nextTarget = _levelThresholds[nextIdx];
    final progress = nextTarget > 0
        ? (widget.totalExp / nextTarget).clamp(0.0, 1.0)
        : 1.0;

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
            stops: [0.0, 0.35, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 30,
                        color: _inkPrimary,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Levels of Advanced Voice Room',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _inkPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${widget.roomTitle} • Lv.$level'),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: _inkPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: _cardBorder),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    children: [
                      // Top Level Badge Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFE0F7FA), Color(0xFFEFF6FF)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _accentBlue.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/badges/level_$level.png',
                              width: 112,
                              height: 84,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 7,
                                backgroundColor: Colors.white,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  _accentBlue,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Lv$level',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _inkPrimary,
                                  ),
                                ),
                                Text(
                                  level < 10
                                      ? '${widget.totalExp}/$nextTarget'
                                      : '${widget.totalExp} (MAX)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _accentBlue,
                                  ),
                                ),
                                Text(
                                  level < 10 ? 'Lv${level + 1}' : 'MAX',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _inkPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Pill Tab Bar
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LevelTabButton(
                              label: 'Tasks Today',
                              selected: _tabIndex == 0,
                              onTap: () => setState(() => _tabIndex = 0),
                            ),
                            _LevelTabButton(
                              label: 'Level Explanation',
                              selected: _tabIndex == 1,
                              onTap: () => setState(() => _tabIndex = 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (_tabIndex == 0)
                        _TasksTodayTab(expToday: widget.expToday)
                      else
                        const _LevelExplanationTab(rows: _rows),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelTabButton extends StatelessWidget {
  const _LevelTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

class _TasksTodayTab extends StatelessWidget {
  const _TasksTodayTab({required this.expToday});

  final int expToday;

  @override
  Widget build(BuildContext context) {
    final playExp = expToday.clamp(0, 5000);
    final giftExp = (expToday > 5000 ? expToday - 5000 : 0).clamp(0, 50000);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TaskProgressRow(
          title: 'Play Voice Room',
          myContribution: '$playExp',
          progress: playExp / 5000,
          ruleText: '5 Minute / 5 EXP (Double for VIP)',
          countText: '$playExp/5000',
        ),
        const SizedBox(height: 22),
        _TaskProgressRow(
          title: 'Send Gifts or Red Packets',
          myContribution: '$giftExp',
          progress: giftExp / 50000,
          ruleText: '10 Diamond / 1 EXP',
          countText: '$giftExp/50000',
        ),
        const SizedBox(height: 24),
        const Text(
          '1. The system will only update your Voice Room Calculation once per hour. Only supports 10k or 50k red packet, and it will not be counted as experience when the room is locked\n'
          '2. Each room can receive 55k EXP maximum each day',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.5,
            color: Color(0xFF64748B),
          ),
        ),
      ],
    );
  }
}

class _TaskProgressRow extends StatelessWidget {
  const _TaskProgressRow({
    required this.title,
    required this.myContribution,
    required this.progress,
    required this.ruleText,
    required this.countText,
  });

  final String title;
  final String myContribution;
  final double progress;
  final String ruleText;
  final String countText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            Text(
              'My Contribution: $myContribution',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: const Color(0xFFF1F5F9),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0EA5E9)),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                ruleText,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ),
            Text(
              countText,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LevelExplanationTab extends StatelessWidget {
  const _LevelExplanationTab({required this.rows});

  final List<(int, String, String, String, String, String, String, bool)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 46,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 58,
              columnSpacing: 18,
              horizontalMargin: 12,
              headingTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
              dataTextStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
              columns: const [
                DataColumn(label: Text('Levels')),
                DataColumn(label: Text('EXP')),
                DataColumn(label: Text('Members')),
                DataColumn(label: Text('Admins')),
                DataColumn(label: Text('Co-Owners')),
                DataColumn(label: Text('Rec. Card')),
                DataColumn(label: Text('Background')),
                DataColumn(label: Text('Guest seat')),
              ],
              rows: rows.map((r) {
                return DataRow(
                  cells: [
                    DataCell(
                      Image.asset(
                        'assets/badges/level_${r.$1}.png',
                        width: 40,
                        height: 32,
                        fit: BoxFit.contain,
                      ),
                    ),
                    DataCell(Text(r.$2)),
                    DataCell(Text(r.$3)),
                    DataCell(Text(r.$4)),
                    DataCell(Text(r.$5)),
                    DataCell(Text(r.$6)),
                    DataCell(
                      Text(
                        r.$7,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    DataCell(
                      Icon(
                        r.$8
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 20,
                        color: r.$8
                            ? const Color(0xFF22C55E)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Co-owner is not available in family rooms (More Level Privileges to Come)',
          style: TextStyle(
            fontSize: 12,
            color: Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }
}
