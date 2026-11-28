import 'package:material_ui/material_ui.dart';

/// Luxury 3D game-style title banner with overlapping 3D emblem, glossy gradient,
/// metallic gold border, sparkle stars, and right watermark icon.
class LuxuryTitleBanner extends StatelessWidget {
  const LuxuryTitleBanner({
    super.key,
    this.title = 'VIP Legend',
    this.emblemAsset = 'assets/titles/vip_legend_crown.png',
    this.gradientColors = const [
      Color(0xFF991B1B),
      Color(0xFFDC2626),
      Color(0xFF7F1D1D),
    ],
    this.borderColor = const Color(0xFFFBBF24),
    this.watermarkIcon = Icons.workspace_premium_rounded,
    this.onTap,
  });

  final String title;
  final String emblemAsset;
  final List<Color> gradientColors;
  final Color borderColor;
  final IconData watermarkIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            // Main Glossy Capsule Banner
            Container(
              height: 30,
              margin: const EdgeInsets.only(left: 16),
              padding: const EdgeInsets.fromLTRB(32, 0, 14, 0),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: gradientColors,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: gradientColors.first.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Top glossy shine
                  Positioned(
                    top: 1,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.32),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Small sparkle star
                      const Icon(
                        Icons.auto_awesome,
                        size: 10,
                        color: Color(0xFFFEF08A),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3,
                          shadows: [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 3,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        watermarkIcon,
                        size: 15,
                        color: borderColor.withValues(alpha: 0.55),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Left Overlapping 3D Emblem
            Positioned(
              left: 0,
              child: Image.asset(
                emblemAsset,
                width: 44,
                height: 44,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
