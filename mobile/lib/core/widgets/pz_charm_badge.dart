import 'package:material_ui/material_ui.dart';

enum CharmIconKind { star, diamond, crown }

class CharmTierInfo {
  const CharmTierInfo({
    required this.tier,
    required this.kind,
    required this.assetPath,
    required this.gradient,
  });

  final int tier;
  final CharmIconKind kind;
  final String assetPath;
  final List<Color> gradient;
}

/// Returns the Charm tier (0-7) and icon kind based on PlayZone thresholds:
/// 1k -> Star 1, 4k -> Star 2, 12k -> Star 3,
/// 30k -> Diamond 4, 80k -> Diamond 5, 160k -> Diamond 6,
/// 300k+ -> Crown 7.
CharmTierInfo charmTierFor(int charm) {
  if (charm >= 300000) {
    return const CharmTierInfo(
      tier: 7,
      kind: CharmIconKind.crown,
      assetPath: 'assets/icons/charm_crown.png',
      gradient: [Color(0xFFF59E0B), Color(0xFFD97706)],
    );
  }
  if (charm >= 160000) {
    return const CharmTierInfo(
      tier: 6,
      kind: CharmIconKind.diamond,
      assetPath: 'assets/icons/charm_diamond.png',
      gradient: [Color(0xFF0284C7), Color(0xFF38BDF8)],
    );
  }
  if (charm >= 80000) {
    return const CharmTierInfo(
      tier: 5,
      kind: CharmIconKind.diamond,
      assetPath: 'assets/icons/charm_diamond.png',
      gradient: [Color(0xFF0EA5E9), Color(0xFF38BDF8)],
    );
  }
  if (charm >= 30000) {
    return const CharmTierInfo(
      tier: 4,
      kind: CharmIconKind.diamond,
      assetPath: 'assets/icons/charm_diamond.png',
      gradient: [Color(0xFF0EA5E9), Color(0xFF7DD3FC)],
    );
  }
  if (charm >= 12000) {
    return const CharmTierInfo(
      tier: 3,
      kind: CharmIconKind.star,
      assetPath: 'assets/icons/charm_star.png',
      gradient: [Color(0xFF4F46E5), Color(0xFF818CF8)],
    );
  }
  if (charm >= 4000) {
    return const CharmTierInfo(
      tier: 2,
      kind: CharmIconKind.star,
      assetPath: 'assets/icons/charm_star.png',
      gradient: [Color(0xFF6366F1), Color(0xFF38BDF8)],
    );
  }
  if (charm >= 1000) {
    return const CharmTierInfo(
      tier: 1,
      kind: CharmIconKind.star,
      assetPath: 'assets/icons/charm_star.png',
      gradient: [Color(0xFF64748B), Color(0xFF94A3B8)],
    );
  }
  return const CharmTierInfo(
    tier: 0,
    kind: CharmIconKind.star,
    assetPath: 'assets/icons/charm_star.png',
    gradient: [Color(0xFF94A3B8), Color(0xFFCBD5E1)],
  );
}

/// Pill badge showing Charm tier icon (with tier number 1-7) + total charm count.
class PZCharmBadge extends StatelessWidget {
  const PZCharmBadge({
    super.key,
    required this.charm,
    this.compact = false,
  });

  final int charm;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final info = charmTierFor(charm);
    final iconSize = compact ? 15.0 : 18.0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: info.gradient),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: info.gradient.first.withValues(alpha: 0.28),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: iconSize + (info.tier > 0 ? 5 : 0),
            height: iconSize + 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: Image.asset(
                    info.assetPath,
                    width: iconSize,
                    height: iconSize,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(
                      _fallbackIcon(info.kind),
                      size: iconSize,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (info.tier > 0)
                  Positioned(
                    right: 0,
                    bottom: -1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${info.tier}',
                        style: TextStyle(
                          fontSize: compact ? 8.5 : 9.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$charm',
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  IconData _fallbackIcon(CharmIconKind kind) {
    switch (kind) {
      case CharmIconKind.crown:
        return Icons.workspace_premium_rounded;
      case CharmIconKind.diamond:
        return Icons.diamond_rounded;
      case CharmIconKind.star:
        return Icons.star_rounded;
    }
  }
}
