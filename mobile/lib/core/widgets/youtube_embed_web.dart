import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

/// Controller for embedded YouTube playback.
class PZYouTubeController {
  void Function()? _onPlay;
  void Function()? _onPause;
  void Function(double seconds)? _onSeek;

  void play() => _onPlay?.call();
  void pause() => _onPause?.call();
  void seekTo(double seconds) => _onSeek?.call(seconds);
}

/// Web iframe implementation with YouTube JS API postMessage control.
class PlatformYouTubeEmbed extends StatefulWidget {
  const PlatformYouTubeEmbed({
    super.key,
    required this.videoId,
    required this.controller,
    this.onStateChanged,
  });

  final String videoId;
  final PZYouTubeController controller;
  final void Function(double currentSec, double durationSec, bool isPlaying)?
      onStateChanged;

  @override
  State<PlatformYouTubeEmbed> createState() => _PlatformYouTubeEmbedState();
}

class _PlatformYouTubeEmbedState extends State<PlatformYouTubeEmbed> {
  web.HTMLIFrameElement? _iframe;
  StreamSubscription<web.MessageEvent>? _msgSub;
  Timer? _listenTimer;
  double _current = 0;
  double _duration = 0;
  bool _isPlaying = true;

  @override
  void initState() {
    super.initState();
    widget.controller._onPlay = () => _postCommand('playVideo');
    widget.controller._onPause = () => _postCommand('pauseVideo');
    widget.controller._onSeek = (sec) => _postCommand('seekTo', [sec, true]);

    _msgSub = web.window.onMessage.listen((event) {
      final raw = event.data?.dartify();
      if (raw is! String) return;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) return;
        if (decoded['event'] == 'infoDelivery' && decoded['info'] is Map) {
          final info = decoded['info'] as Map;
          if (info['currentTime'] is num) {
            _current = (info['currentTime'] as num).toDouble();
          }
          if (info['duration'] is num) {
            _duration = (info['duration'] as num).toDouble();
          }
          if (info['playerState'] is num) {
            _isPlaying = (info['playerState'] as num).toInt() == 1;
          }
          widget.onStateChanged?.call(_current, _duration, _isPlaying);
        }
      } catch (_) {}
    });

    _listenTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _sendListening();
    });
  }

  void _sendListening() {
    final win = _iframe?.contentWindow;
    if (win == null) return;
    win.postMessage(
      jsonEncode({'event': 'listening', 'id': widget.videoId}).toJS,
      '*'.toJS,
    );
  }

  void _postCommand(String func, [List<dynamic> args = const []]) {
    final win = _iframe?.contentWindow;
    if (win == null) return;
    win.postMessage(
      jsonEncode({'event': 'command', 'func': func, 'args': args}).toJS,
      '*'.toJS,
    );
  }

  @override
  void dispose() {
    _listenTimer?.cancel();
    _msgSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView.fromTagName(
      key: ValueKey(widget.videoId),
      tagName: 'iframe',
      onElementCreated: (element) {
        final iframe = element as web.HTMLIFrameElement;
        _iframe = iframe;
        final origin = Uri.encodeComponent(web.window.location.origin);
        iframe.src =
            'https://www.youtube.com/embed/${widget.videoId}?enablejsapi=1&origin=$origin&autoplay=1&controls=0&fs=0&cc_load_policy=0&rel=0&iv_load_policy=3&modestbranding=1&disablekb=1&playsinline=1';
        iframe.style.border = 'none';
        iframe.style.width = '100%';
        iframe.style.height = '100%';
        iframe.style.pointerEvents = 'none';
        iframe.allow = 'autoplay; encrypted-media';
        iframe.allowFullscreen = false;
      },
    );
  }
}
