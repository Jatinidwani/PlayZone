import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';

/// Circular user avatar with optional photo URL, online dot, and transparent speaking waves.
class PZAvatar extends StatefulWidget {
  const PZAvatar({
    super.key,
    required this.initials,
    this.avatarUrl,
    this.size = 48,
    this.isOnline = false,
    this.isSpeaking = false,
    this.icon,
  });

  final String initials;
  final String? avatarUrl;
  final double size;
  final bool isOnline;
  final bool isSpeaking;
  final IconData? icon;

  @override
  State<PZAvatar> createState() => _PZAvatarState();
}

class _PZAvatarState extends State<PZAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isSpeaking) {
      _waveCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PZAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSpeaking != oldWidget.isSpeaking) {
      if (widget.isSpeaking) {
        _waveCtrl.repeat();
      } else {
        _waveCtrl.stop();
        _waveCtrl.reset();
      }
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = ApiClient.resolveImageUrl(widget.avatarUrl);
    final hasPhoto = resolvedUrl.isNotEmpty;

    Widget fallbackContent() => Center(
          child: widget.icon != null
              ? Icon(
                  widget.icon,
                  size: widget.size * 0.48,
                  color: AppColors.textPrimary,
                )
              : Text(
                  widget.initials,
                  style: TextStyle(
                    fontSize: widget.size * 0.34,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
        );

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (widget.isSpeaking)
            AnimatedBuilder(
              animation: _waveCtrl,
              builder: (context, _) {
                return CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: _SpeakingWavesPainter(progress: _waveCtrl.value),
                );
              },
            ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceElevated,
              border: Border.all(
                color: AppColors.border,
                width: 1.2,
              ),
            ),
            child: ClipOval(
              child: hasPhoto
                  ? Image.network(
                      resolvedUrl,
                      key: ValueKey(resolvedUrl),
                      width: widget.size,
                      height: widget.size,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      frameBuilder: (
                        context,
                        child,
                        frame,
                        wasSynchronouslyLoaded,
                      ) {
                        if (wasSynchronouslyLoaded || frame != null) {
                          return child;
                        }
                        return fallbackContent();
                      },
                      errorBuilder: (_, _, _) => fallbackContent(),
                    )
                  : fallbackContent(),
            ),
          ),
          if (widget.isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: widget.size * 0.28,
                height: widget.size * 0.28,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.background, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SpeakingWavesPainter extends CustomPainter {
  _SpeakingWavesPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width / 2;

    for (final offset in [0.0, 0.5]) {
      final t = (progress + offset) % 1.0;
      final radius = baseRadius + t * (size.width * 0.26);
      final alpha = (1.0 - t) * 0.34;
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * (1.0 - t * 0.5);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeakingWavesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
