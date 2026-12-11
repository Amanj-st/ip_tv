import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'data.dart';
import 'package:cached_network_image/cached_network_image.dart';
const gold = Color(0xFFF5B82E);

class Player extends StatefulWidget {
  const Player({super.key, required this.channels, required this.start});
  final List<Channel> channels;
  final int start;

  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
final player = mk.Player(
  configuration: const mk.PlayerConfiguration(
    bufferSize: 96 * 1024 * 1024,
    title: 'کورد تیڤی',
    protocolWhitelist: [
      'file', 'http', 'https', 'tcp', 'tls', 'crypto',
      'hls', 'applehttp', 'udp', 'rtp', 'data', 'httpproxy'
    ],
  ),
);
  late final video = VideoController(player);
  late int index = widget.start;

  final subs = <StreamSubscription>[];
  Timer? retryTimer, hideTimer;
  int retries = 0;
  bool info = true, failed = false, loading = true;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    subs.add(player.stream.error.listen((_) => _retry()));
    subs.add(player.stream.completed.listen((done) {
      if (done) _retry();
    }));
    subs.add(player.stream.playing.listen((p) {
      if (p) {
        retries = 0;
        if (mounted) setState(() => loading = false);
      }
    }));
    subs.add(player.stream.buffering.listen((b) {
      if (mounted) setState(() => loading = b);
    }));

    _open();
  }

  void _open() {
    failed = false;
    loading = true;
    final c = widget.channels[index];
   // زیادکردنی Referer و هەندێک headerی تر
final headers = <String, String>{
  'User-Agent': c.agent ??
      'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
  'Referer': c.url.contains('http://') ? c.url : 'https://www.google.com/',
  'Accept': '*/*',
};
player.open(mk.Media(c.url, httpHeaders: headers));
    _showInfo();
  }

  void _retry() {
    if (!mounted) return;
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
    if (index < 0) index = widget.channels.length - 1;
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
    WakelockPlus.disable();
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
          const SingleActivator(LogicalKeyboardKey.escape): () => Get.back(),
          const SingleActivator(LogicalKeyboardKey.mediaPlayPause): () {
            player.playOrPause();
            _showInfo();
          },
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            onTap: _showInfo,
            onVerticalDragEnd: (d) =>
                _zap((d.primaryVelocity ?? 0) < 0 ? 1 : -1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Video(
                  controller: video,
                  controls: NoVideoControls,
                  fit: BoxFit.contain,
                ),
                if (loading && !failed)
                  const Center(
                    child: CircularProgressIndicator(color: gold),
                  ),
                if (failed)
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.tv_off,
                            size: 60, color: Colors.white54),
                        const SizedBox(height: 16),
                        const Text('ئەم کەناڵە ئێستا کارناکات',
                            style: TextStyle(fontSize: 18)),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () {
                                retries = 0;
                                _open();
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('دووبارە'),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: () => _zap(1),
                              icon: const Icon(Icons.skip_next),
                              label: const Text('کەناڵی داهاتوو'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (info) _buildInfoOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoOverlay() {
    final c = widget.channels[index];
    return PositionedDirectional(
      start: 24,
      end: 24,
      bottom: 24,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: info ? 1 : 0,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.75),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: gold.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              if (c.logo.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: CachedNetworkImage(
  imageUrl: c.logo,
  width: 50,
  height: 50,
  memCacheWidth: 100,
  errorWidget: (_, __, ___) => const SizedBox(),
)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${c.group} • ${index + 1}/${widget.channels.length}',
                      style: const TextStyle(
                          fontSize: 13, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              // ✅ تەنها ئایکۆنی باک
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Get.back(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}