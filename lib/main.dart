import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart' hide Player;
import 'data.dart';
import 'player.dart';

const gold = Color(0xFFF5B82E);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(GetMaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
          seedColor: gold, brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF101C24),
    ),
    builder: (_, child) =>
        Directionality(textDirection: TextDirection.rtl, child: child!),
    home: Home(),
  ));
}

class Home extends StatelessWidget {
  Home({super.key});
  final c = Get.put(TvController());

  void _sourceDialog() {
    final url = TextEditingController(),
        user = TextEditingController(),
        pass = TextEditingController();
    Widget field(TextEditingController t, String label, [bool hide = false]) =>
        TextField(
            controller: t,
            obscureText: hide,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: label));
    Get.dialog(AlertDialog(
      title: const Text('زیادکردنی لیست'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          field(url, 'لینکی M3U یان سێرڤەری Xtream'),
          field(user, 'ناوی بەکارهێنەر (تەنها Xtream)'),
          field(pass, 'وشەی نهێنی (تەنها Xtream)', true),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () {
              Get.back();
              c.setSource('');
            },
            child: const Text('سڕینەوە')),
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
            child: const Text('بارکردن')),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('کورد تیڤی'), actions: [
        IconButton(onPressed: c.load, icon: const Icon(Icons.refresh)),
        IconButton(onPressed: _sourceDialog, icon: const Icon(Icons.add_link)),
      ]),
      body: SafeArea(
        child: Obx(() {
          if (c.loading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = c.visible;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => c.query.value = v,
                decoration: const InputDecoration(
                    hintText: 'گەڕان', prefixIcon: Icon(Icons.search)),
              ),
            ),
            SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                children: [
                  for (final g in c.groups)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                          label: Text(g),
                          selected: c.group.value == g,
                          onSelected: (_) => c.group.value = g),
                    ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('هیچ کەناڵێک نییە'))
                  : GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 210,
                              childAspectRatio: 1.25,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12),
                      itemCount: list.length,
                      itemBuilder: (_, i) => ChannelCard(
                        key: ValueKey(list[i].url),
                        channel: list[i],
                        autofocus: i == 0,
                        fav: c.favorites.contains(list[i].url),
                        onTap: () =>
                            Get.to(() => Player(channels: list, start: i)),
                        onFav: () => c.toggleFav(list[i]),
                      ),
                    ),
            ),
          ]);
        }),
      ),
    );
  }
}

class ChannelCard extends StatefulWidget {
  const ChannelCard(
      {super.key,
      required this.channel,
      required this.fav,
      required this.autofocus,
      required this.onTap,
      required this.onFav});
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
    const icon = Icon(Icons.live_tv, size: 44, color: gold);
    return AnimatedScale(
      scale: focused ? 1.06 : 1,
      duration: const Duration(milliseconds: 120),
      child: Material(
        color: const Color(0xFF1B2C37),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
                color: focused ? gold : Colors.transparent, width: 3)),
        // OK = play, long press OK = favorite
        child: InkWell(
          autofocus: widget.autofocus,
          onFocusChange: (v) => setState(() => focused = v),
          onTap: widget.onTap,
          onLongPress: widget.onFav,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Expanded(
                child: widget.channel.logo.isEmpty
                    ? icon
                    : Image.network(widget.channel.logo,
                        cacheWidth: 300, errorBuilder: (_, __, ___) => icon),
              ),
              Text('${widget.fav ? '★ ' : ''}${widget.channel.name}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}
