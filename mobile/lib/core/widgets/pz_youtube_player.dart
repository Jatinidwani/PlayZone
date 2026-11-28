import 'package:material_ui/material_ui.dart';

import 'youtube_embed_mobile.dart'
    if (dart.library.js_interop) 'youtube_embed_web.dart';

/// Extracts a YouTube 11-character video ID from any standard YouTube URL or raw ID.
String? extractYouTubeVideoId(String raw) {
  final input = raw.trim();
  if (input.isEmpty) return null;
  if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(input)) return input;

  final uri = Uri.tryParse(input);
  if (uri == null) return null;
  final v = uri.queryParameters['v'];
  if (v != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(v)) return v;

  if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
    final seg = uri.pathSegments.first;
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(seg)) return seg;
  }

  final idx = uri.pathSegments.indexWhere(
    (s) => s == 'embed' || s == 'shorts' || s == 'live',
  );
  if (idx != -1 && idx + 1 < uri.pathSegments.length) {
    final seg = uri.pathSegments[idx + 1];
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(seg)) return seg;
  }
  return null;
}

/// Unclickable YouTube player with Owner-only custom Play/Pause & Seekbar overlay.
class PZYouTubePlayer extends StatefulWidget {
  const PZYouTubePlayer({
    super.key,
    required this.videoId,
    this.canControl = false,
  });

  final String videoId;
  final bool canControl;

  @override
  State<PZYouTubePlayer> createState() => _PZYouTubePlayerState();
}

class _PZYouTubePlayerState extends State<PZYouTubePlayer> {
  final PZYouTubeController _ctrl = PZYouTubeController();
  double _current = 0;
  double _duration = 0;
  bool _isPlaying = true;
  bool _isDragging = false;
  double _dragValue = 0;

  String _fmt(double sec) {
    final total = sec.isFinite && sec > 0 ? sec.round() : 0;
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final maxSec = _duration > 1 ? _duration : 100.0;
    final sliderVal = (_isDragging ? _dragValue : _current).clamp(0.0, maxSec);

    return Stack(
      fit: StackFit.expand,
      children: [
        // AbsorbPointer + full transparent shield make the entire YouTube player unclickable
        AbsorbPointer(
          absorbing: true,
          child: PlatformYouTubeEmbed(
            videoId: widget.videoId,
            controller: _ctrl,
            onStateChanged: (cur, dur, playing) {
              if (!mounted || _isDragging) return;
              setState(() {
                _current = cur;
                _duration = dur;
                _isPlaying = playing;
              });
            },
          ),
        ),
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            onDoubleTap: () {},
            child: const SizedBox.expand(),
          ),
        ),

        if (widget.canControl)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 12, 10, 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.78),
                  ],
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_isPlaying) {
                        _ctrl.pause();
                      } else {
                        _ctrl.play();
                      }
                      setState(() => _isPlaying = !_isPlaying);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  Text(
                    _fmt(sliderVal),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Colors.white70,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2.5,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5.5,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 11,
                        ),
                        activeTrackColor: const Color(0xFF38BDF8),
                        inactiveTrackColor: Colors.white24,
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: sliderVal,
                        min: 0,
                        max: maxSec,
                        onChangeStart: (v) {
                          setState(() {
                            _isDragging = true;
                            _dragValue = v;
                          });
                        },
                        onChanged: (v) => setState(() => _dragValue = v),
                        onChangeEnd: (v) {
                          _ctrl.seekTo(v);
                          setState(() {
                            _isDragging = false;
                            _current = v;
                          });
                        },
                      ),
                    ),
                  ),
                  Text(
                    _fmt(_duration),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Colors.white70,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
