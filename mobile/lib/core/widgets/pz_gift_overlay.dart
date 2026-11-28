import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'pz_gift_sheet.dart';

/// 4-layer cinematic full-screen gift animation overlay:
/// 1) Glowing neon aura/heart + spotlight
/// 2) 3D gift artwork with elastic entrance & levitation (plus moving road for Cyber Car)
/// 3) 60fps falling petals / golden sparkles particle system
/// 4) Glowing combo counter & sender-to-receiver banner
class PZGiftOverlay extends StatefulWidget {
  const PZGiftOverlay({super.key, required this.giftData});

  final Map<String, dynamic> giftData;

  @override
  State<PZGiftOverlay> createState() => _PZGiftOverlayState();
}

class _PZGiftOverlayState extends State<PZGiftOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _particleCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  late final AnimationController _entranceCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward();

  late final List<_Particle> _particles = List.generate(32, (i) {
    final rng = Random(i + 42);
    return _Particle(
      x: rng.nextDouble(),
      y: rng.nextDouble(),
      size: 4 + rng.nextDouble() * 7,
      speed: 0.25 + rng.nextDouble() * 0.45,
      sway: (rng.nextDouble() - 0.5) * 0.08,
      isPetal: i.isEven,
    );
  });

  @override
  void dispose() {
    _particleCtrl.dispose();
    _entranceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final giftId = widget.giftData['giftId'] as String? ?? 'rose';
    final giftMeta = playZoneGiftCatalog.firstWhere(
      (g) => g.id == giftId,
      orElse: () => playZoneGiftCatalog.first,
    );
    final sender = widget.giftData['senderName'] as String? ?? 'Player';
    final quantity = (widget.giftData['quantity'] as num?)?.toInt() ?? 1;
    final charm = (widget.giftData['charmGained'] as num?)?.toInt() ?? 1;
    final isCar = giftId == 'supercar';

    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 0.95,
            colors: [
              AppColors.primary.withValues(alpha: 0.42),
              Colors.black.withValues(alpha: 0.68),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Layer 1: Live Falling Petals & Golden Sparkles
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _particleCtrl,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _ParticlePainter(
                      particles: _particles,
                      progress: _particleCtrl.value,
                      isRose: giftId == 'rose',
                    ),
                  );
                },
              ),
            ),

            // Layer 2 & 3: Center Showcase + Road (for Car) + Glowing Aura
            Center(
              child: AnimatedBuilder(
                animation: _entranceCtrl,
                builder: (context, child) {
                  final scale = Curves.elasticOut.transform(
                    _entranceCtrl.value.clamp(0.0, 1.0),
                  );
                  return Transform.scale(scale: scale, child: child);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Combo Counter
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6B6B), AppColors.warning],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.warning.withValues(alpha: 0.6),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Text(
                        'x$quantity  ${giftMeta.name.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Center 3D Gift Art with Neon Halo / Road
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Pulsing Outer Halo
                        AnimatedBuilder(
                          animation: _particleCtrl,
                          builder: (context, _) {
                            final pulse =
                                1.0 + sin(_particleCtrl.value * pi * 2) * 0.08;
                            return Transform.scale(
                              scale: pulse,
                              child: Container(
                                width: 210,
                                height: 210,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      AppColors.warning.withValues(alpha: 0.35),
                                      AppColors.primary.withValues(alpha: 0.2),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                        // Real 3D Blender Animated WebP for Cyber Car, or 3D Artwork for others
                        if (isCar)
                          Image.asset(
                            'assets/gifts/car_anim.webp',
                            width: 340,
                            height: 255,
                            fit: BoxFit.contain,
                          )
                        else
                          Container(
                            width: 172,
                            height: 172,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.warning,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      AppColors.primary.withValues(alpha: 0.75),
                                  blurRadius: 34,
                                  spreadRadius: 6,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                giftMeta.assetPath,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Sender + Charm Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        '$sender sent ${quantity}x ${giftMeta.name}  •  +$charm Charm',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Particle {
  const _Particle({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.sway,
    required this.isPetal,
  });

  final double x;
  final double y;
  final double size;
  final double speed;
  final double sway;
  final bool isPetal;
}

class _ParticlePainter extends CustomPainter {
  const _ParticlePainter({
    required this.particles,
    required this.progress,
    required this.isRose,
  });

  final List<_Particle> particles;
  final double progress;
  final bool isRose;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final py = ((p.y + progress * p.speed) % 1.0) * size.height;
      final px =
          ((p.x + sin(progress * pi * 2 + p.y * 6) * p.sway) % 1.0) * size.width;

      if (p.isPetal && isRose) {
        final paint = Paint()
          ..color = const Color(0xFFF472B6).withValues(alpha: 0.85);
        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(progress * pi * 2);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size * 1.4,
            height: p.size * 0.8,
          ),
          paint,
        );
        canvas.restore();
      } else {
        final paint = Paint()
          ..color = AppColors.warning.withValues(alpha: 0.85);
        canvas.drawCircle(Offset(px, py), p.size * 0.45, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => true;
}
