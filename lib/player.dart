import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart';
import 'data.dart';

class Player extends StatefulWidget {
  const Player({super.key, required this.channels, required this.start});
  final List<Channel> channels;
  final int start;
  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  final player = mk.Player(
      configuration: const mk.PlayerConfiguration(bufferSize: 64 * 1024 * 1024));
  late final video = VideoController(player);
  late int index = widget.start;
  final subs = <StreamSubscription>[];
  Timer? retryTimer, hideTimer;
  int retries = 0;
  bool info = true, failed = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    subs.add(player.stream.error.listen((_) => _retry()));
    subs.add(player.stream.completed.listen((done) {
      if (done) _retry();
    }));
    subs.add(player.stream.playing.listen((p) {
      if (p && player.state.position > Duration.zero) retries = 0;
    }));
    _open();
  }

  void _open() {
    final c = widget.channels[index];
    player.open(mk.Media(c.url,
        httpHeaders: c.agent == null ? null : {'User-Agent': c.agent!}));
    _showInfo();
  }

  void _retry() {
    if (retryTimer?.isActive ?? false) return;
    if (retries >= 5) {
      setState(() => failed = true);
      return;
    }
    retries++;
    retryTimer = Timer(const Duration(seconds: 3), _open);
  }

  void _zap(int step) {
    retryTimer?.cancel();
    retries = 0;
    failed = false;
    index = (index + step) % widget.channels.length;
    _open();
  }

  void _showInfo() {
    hideTimer?.cancel();
    setState(() => info = true);
    hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => info = false);
    });
  }

  @override
  void dispose() {
    retryTimer?.cancel();
    hideTimer?.cancel();
    for (final s in subs) {
      s.cancel();
    }
    player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _zap(1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _zap(-1),
          const SingleActivator(LogicalKeyboardKey.channelUp): () => _zap(1),
          const SingleActivator(LogicalKeyboardKey.channelDown): () => _zap(-1),
          const SingleActivator(LogicalKeyboardKey.select): _showInfo,
          const SingleActivator(LogicalKeyboardKey.enter): _showInfo,
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            onTap: _showInfo,
            onVerticalDragEnd: (d) =>
                _zap((d.primaryVelocity ?? 0) < 0 ? 1 : -1),
            child: Stack(fit: StackFit.expand, children: [
              Video(controller: video, controls: NoVideoControls),
              if (failed)
                const Center(child: Text('ئەم کەناڵە ئێستا کارناکات')),
              if (info)
                PositionedDirectional(
                  start: 24,
                  bottom: 24,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    color: Colors.black54,
                    child: Text(widget.channels[index].name,
                        style: const TextStyle(fontSize: 22)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
