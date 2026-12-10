import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Channel {
  Channel(this.name, this.url, this.group, this.logo, this.agent);
  final String name, url, group, logo;
  final String? agent;
}

List<Channel> parseM3u(String text) {
  final out = <Channel>[];
  final attr = RegExp(r'([\w-]+)="([^"]*)"');
  var name = '', group = '', logo = '';
  String? agent;
  for (var line in const LineSplitter().convert(text)) {
    line = line.trim();
    if (line.startsWith('#EXTINF')) {
      final a = {for (final m in attr.allMatches(line)) m[1]!: m[2]!};
      final bare = line.replaceAll(attr, '');
      final i = bare.indexOf(',');
      name = i < 0 ? '' : bare.substring(i + 1).trim();
      group = a['group-title'] ?? '';
      logo = a['tvg-logo'] ?? '';
    } else if (line.startsWith('#EXTVLCOPT:http-user-agent=')) {
      agent = line.substring(line.indexOf('=') + 1);
    } else if (line.isNotEmpty && !line.startsWith('#')) {
      out.add(Channel(name.isEmpty ? line : name, line,
          group.isEmpty ? 'گشتی' : group, logo, agent));
      name = group = logo = '';
      agent = null;
    }
  }
  return out;
}

const all = 'هەموو', favs = 'دڵخوازەکان';

// iptv-org: publicly available streams, updated by the community
const _base = 'https://iptv-org.github.io/iptv';
const builtIn = {
  'کوردی': 'languages/kur',
  'فیلم': 'categories/movies',
  'دۆکیومێنتاری': 'categories/documentary',
  'منداڵان': 'categories/kids',
  'کارتۆن': 'categories/animation',
  'سروشت و ئاژەڵ': 'categories/outdoor',
};

Future<List<Channel>> _fetch(String url) async {
  final r =
      await http.get(Uri.parse(url)).timeout(const Duration(seconds: 40));
  if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
  return parseM3u(utf8.decode(r.bodyBytes, allowMalformed: true));
}

class TvController extends GetxController {
  final channels = <Channel>[].obs;
  final favorites = <String>{}.obs;
  final group = all.obs, query = ''.obs;
  final loading = false.obs;
  late SharedPreferences prefs;

  @override
  void onInit() {
    super.onInit();
    _start();
  }

  Future<void> _start() async {
    prefs = await SharedPreferences.getInstance();
    favorites.addAll(prefs.getStringList('fav') ?? []);
    await load();
  }

  Future<void> load() async {
    loading.value = true;
    final list = parseM3u(await rootBundle.loadString('assets/kurdistan.m3u'));
    var failed = false;
    final parts = await Future.wait(builtIn.entries.map((e) async {
      try {
        final items = await _fetch('$_base/${e.value}.m3u');
        return [
          for (final c in items)
            Channel(c.name, c.url, e.key, c.logo, c.agent)
        ];
      } catch (_) {
        failed = true;
        return <Channel>[];
      }
    }));
    list.addAll(parts.expand((p) => p));
    final source = prefs.getString('source') ?? '';
    if (source.isNotEmpty) {
      try {
        list.addAll(await _fetch(source));
      } catch (_) {
        failed = true;
      }
    }
    if (failed) {
      Get.snackbar('هەندێک لیست بارنەبوو', 'ئینتەرنێت یان لینکەکە بپشکنە');
    }
    final seen = <String>{};
    list.retainWhere((c) => seen.add(c.url));
    channels.assignAll(list);
    group.value = all;
    loading.value = false;
  }

  Future<void> setSource(String url) async {
    await prefs.setString('source', url);
    await load();
  }

  List<String> get groups => [all, favs, ...{for (final c in channels) c.group}];

  List<Channel> get visible => channels.where((c) {
        final g = group.value;
        return (g == all ||
                (g == favs ? favorites.contains(c.url) : c.group == g)) &&
            c.name.toLowerCase().contains(query.value.toLowerCase());
      }).toList();

  void toggleFav(Channel c) {
    if (!favorites.remove(c.url)) favorites.add(c.url);
    prefs.setStringList('fav', favorites.toList());
  }
}
