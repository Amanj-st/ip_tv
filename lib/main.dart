import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart' hide Player;
import 'data.dart';
import 'player.dart';
import 'package:cached_network_image/cached_network_image.dart';

const gold = Color(0xFFF5B82E);
const darkBg = Color(0xFF0D161D);
const cardBg = Color(0xFF16252F);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.portraitUp,
  ]);
  runApp(const KurdTvApp());
}

class KurdTvApp extends StatelessWidget {
  const KurdTvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'کورد تیڤی',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: gold,
          brightness: Brightness.dark,
          surface: darkBg,
        ),
        scaffoldBackgroundColor: darkBg,
        cardColor: cardBg,
        fontFamily: 'Roboto',
        chipTheme: ChipThemeData(
          backgroundColor: cardBg,
          selectedColor: gold.withOpacity(0.3),
          side: BorderSide(color: gold.withOpacity(0.4)),
          labelStyle: const TextStyle(color: Colors.white),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      builder: (_, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final c = Get.put(TvController());
  final searchCtrl = TextEditingController();
  final searchFocus = FocusNode();
  final sideFocus = FocusNode();
  bool sideOpen = true;

  @override
  void dispose() {
    searchCtrl.dispose();
    searchFocus.dispose();
    sideFocus.dispose();
    super.dispose();
  }

  void _sourceDialog() {
    final url = TextEditingController();
    final user = TextEditingController();
    final pass = TextEditingController();
    final name = TextEditingController();

    Widget field(TextEditingController t, String label,
            {bool hide = false, TextInputType? type}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TextField(
            controller: t,
            obscureText: hide,
            keyboardType: type,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: label),
          ),
        );

    Get.dialog(
      AlertDialog(
        title: const Text('زیادکردنی لیست'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field(name, 'ناوی لیست (ئارەزوومەندانە)'),
              field(url, 'لینکی M3U یان سێرڤەری Xtream',
                  type: TextInputType.url),
              field(user, 'ناوی بەکارهێنەر (تەنها Xtream)'),
              field(pass, 'وشەی نهێنی (تەنها Xtream)', hide: true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
              c.setSource('');
            },
            child: const Text('سڕینەوە'),
          ),
          FilledButton(
            onPressed: () {
              var link = url.text.trim();
              if (link.isEmpty) return;
              if (user.text.isNotEmpty) {
                final base = link.replaceAll(RegExp(r'/+$'), '');
                link = Uri.parse('$base/get.php').replace(queryParameters: {
                  'username': user.text.trim(),
                  'password': pass.text.trim(),
                  'type': 'm3u_plus',
                  'output': 'ts',
                }).toString();
              }
              Get.back();
              c.setSource(link);
            },
            child: const Text('بارکردن'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 900;

    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          if (c.loading.value && c.channels.isEmpty) {
            return const _LoadingScreen();
          }
          return CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyF): () {
                searchFocus.requestFocus();
              },
            },
            child: Focus(
              autofocus: true,
              child: Row(
                children: [
                  if (isWide && sideOpen) _buildSidebar(),
                  Expanded(child: _buildMain(isWide)),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSidebar() {
    return Material(
      color: cardBg.withOpacity(0.5),
      child: SizedBox(
        width: 220,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.live_tv, color: gold, size: 28),
                  SizedBox(width: 10),
                  Text('کورد تیڤی',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: gold)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Focus(
                focusNode: sideFocus,
                child: Obx(() => ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: c.groups.length,
                      itemBuilder: (_, i) {
                        final g = c.groups[i];
                        return _SideItem(
                          label: g,
                          icon: _groupIcon(g),
                          selected: c.group.value == g,
                          onTap: () => c.group.value = g,
                        );
                      },
                    )),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.add_link, color: gold),
              title: const Text('زیادکردنی لیست'),
              onTap: _sourceDialog,
            ),
            ListTile(
              leading: const Icon(Icons.refresh, color: gold),
              title: const Text('نوێکردنەوە'),
              onTap: c.load,
            ),
          ],
        ),
      ),
    );
  }

  IconData _groupIcon(String g) {
    if (g == all) return Icons.apps;
    if (g == favs) return Icons.star;
    if (g == recent) return Icons.history;
    return Icons.folder;
  }

  Widget _buildMain(bool isWide) {
    return Obx(() {
      // ✅ کاش نوێ بکەرەوە ئەگەر dirty بێت
      if (c.visibleDirty.value) {
        c.visibleCache.assignAll(c.computeVisible());
        c.visibleDirty.value = false;
      }
      final list = c.visibleCache;

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                if (!isWide)
                  IconButton(
                    icon: const Icon(Icons.menu, color: gold),
                    onPressed: () => Get.dialog(
                      SafeArea(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            width: 240,
                            height: double.infinity,
                            child: _buildSidebar(),
                          ),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: TextField(
                    controller: searchCtrl,
                    focusNode: searchFocus,
                    onChanged: (v) => c.query.value = v,
                    decoration: InputDecoration(
                      hintText: 'گەڕان بۆ کەناڵ...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: c.query.value.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                searchCtrl.clear();
                                c.query.value = '';
                              })
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.refresh, color: gold),
                  onPressed: c.load,
                ),
                if (!isWide)
                  IconButton(
                    icon: const Icon(Icons.add_link, color: gold),
                    onPressed: _sourceDialog,
                  ),
              ],
            ),
          ),
          if (!isWide)
            SizedBox(
              height: 50,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: c.groups.length,
                itemBuilder: (_, i) {
                  final g = c.groups[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(g),
                      selected: c.group.value == g,
                      onSelected: (_) => c.group.value = g,
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: list.isEmpty
                ? _EmptyState(
                    message: c.error.value.isNotEmpty
                        ? c.error.value
                        : 'هیچ کەناڵێک نییە')
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: isWide ? 200 : 160,
                      childAspectRatio: 1.1,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) => RepaintBoundary(
                      child: ChannelCard(
                        key: ValueKey(list[i].url),
                        channel: list[i],
                        autofocus: i == 0,
                        fav: c.favorites.contains(list[i].url),
                        onTap: () {
                          c.addRecent(list[i]);
                          Get.to(() => Player(channels: list, start: i));
                        },
                        onFav: () => c.toggleFav(list[i]),
                      ),
                    ),
                  ),
          ),
        ],
      );
    });
  }
}

class _SideItem extends StatefulWidget {
  const _SideItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SideItem> createState() => _SideItemState();
}

class _SideItemState extends State<_SideItem> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (v) => setState(() => focused = v),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? gold.withOpacity(0.2)
                : focused
                    ? Colors.white10
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: focused
                ? Border.all(color: gold, width: 2)
                : Border.all(color: Colors.transparent),
          ),
          child: Row(
            children: [
              Icon(widget.icon,
                  color: widget.selected ? gold : Colors.white70, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: widget.selected ? gold : Colors.white,
                    fontWeight:
                        widget.selected ? FontWeight.bold : FontWeight.normal,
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

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: gold),
          SizedBox(height: 20),
          Text('بارکردنی کەناڵەکان...', style: TextStyle(fontSize: 16)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.tv_off, size: 60, color: Colors.white24),
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }
}

class ChannelCard extends StatefulWidget {
  const ChannelCard({
    super.key,
    required this.channel,
    required this.fav,
    required this.autofocus,
    required this.onTap,
    required this.onFav,
  });
  final Channel channel;
  final bool fav, autofocus;
  final VoidCallback onTap, onFav;

  @override
  State<ChannelCard> createState() => _CardState();
}

class _CardState extends State<ChannelCard> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: focused ? 1.07 : 1,
      duration: const Duration(milliseconds: 120),
      child: Material(
        color: cardBg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: focused ? gold : Colors.transparent,
            width: 3,
          ),
        ),
        child: InkWell(
          autofocus: widget.autofocus,
          onFocusChange: (v) => setState(() => focused = v),
          onTap: widget.onTap,
          onLongPress: widget.onFav,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Expanded(
                      child: widget.channel.logo.isEmpty
                          ? const Icon(Icons.live_tv, size: 44, color: gold)
                          : CachedNetworkImage(
                              imageUrl: widget.channel.logo,
                              memCacheWidth: 300,
                              fit: BoxFit.contain,
                              placeholder: (_, __) => const Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                              errorWidget: (_, __, ___) => const Icon(
                                Icons.live_tv,
                                size: 44,
                                color: gold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      widget.channel.group,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              if (widget.fav)
                const Positioned(
                  top: 4,
                  left: 4,
                  child: Icon(Icons.star, color: gold, size: 18),
                ),
            ],
          ),
        ),
      ),
    );
  }
}