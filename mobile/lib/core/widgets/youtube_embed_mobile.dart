import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Controller for embedded YouTube playback.
class PZYouTubeController {
  void Function()? _onPlay;
  void Function()? _onPause;
  void Function(double seconds)? _onSeek;

  void play() => _onPlay?.call();
  void pause() => _onPause?.call();
  void seekTo(double seconds) => _onSeek?.call(seconds);
}

/// Mobile WebView implementation with YouTube IFrame JS API control.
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
  late final WebViewController _webCtrl;
  Timer? _pollTimer;

  String _htmlFor(String videoId) => '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<style>html,body,#player{margin:0;padding:0;width:100%;height:100%;background:#000;overflow:hidden;}</style>
</head>
<body>
<div id="player"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player;
function onYouTubeIframeAPIReady() {
  player = new YT.Player('player', {
    videoId: '$videoId',
    playerVars: {
      autoplay: 1, controls: 0, fs: 0, cc_load_policy: 0,
      rel: 0, iv_load_policy: 3, modestbranding: 1, disablekb: 1, playsinline: 1
    }
  });
}
function pzPlay() { if (player && player.playVideo) player.playVideo(); }
function pzPause() { if (player && player.pauseVideo) player.pauseVideo(); }
function pzSeek(s) { if (player && player.seekTo) player.seekTo(s, true); }
function pzState() {
  if (!player || !player.getCurrentTime) return JSON.stringify({c:0,d:0,p:0});
  return JSON.stringify({
    c: player.getCurrentTime() || 0,
    d: player.getDuration() || 0,
    p: player.getPlayerState ? player.getPlayerState() : 0
  });
}
</script>
</body>
</html>
''';

  @override
  void initState() {
    super.initState();
    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadHtmlString(_htmlFor(widget.videoId));

    widget.controller._onPlay = () => _webCtrl.runJavaScript('pzPlay();');
    widget.controller._onPause = () => _webCtrl.runJavaScript('pzPause();');
    widget.controller._onSeek = (s) => _webCtrl.runJavaScript('pzSeek($s);');

    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      try {
        final raw = await _webCtrl.runJavaScriptReturningResult('pzState();');
        final str = raw.toString().replaceAll(RegExp(r'^"|"$'), '').replaceAll(r'\"', '"');
        final map = jsonDecode(str);
        if (map is Map) {
          widget.onStateChanged?.call(
            (map['c'] as num?)?.toDouble() ?? 0,
            (map['d'] as num?)?.toDouble() ?? 0,
            (map['p'] as num?)?.toInt() == 1,
          );
        }
      } catch (_) {}
    });
  }

  @override
  void didUpdateWidget(covariant PlatformYouTubeEmbed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) {
      _webCtrl.loadHtmlString(_htmlFor(widget.videoId));
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _webCtrl);
  }
}
