import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Channel {
  Channel({
    required this.name,
    required this.url,
    required this.group,
    this.logo = '',
    this.agent,
    this.tvgId = '',
    this.tvgName = '',
  });

  final String name, url, group, logo;
  final String? agent;
  final String tvgId, tvgName;

  String get key => url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Channel && other.url == url);

  @override
  int get hashCode => url.hashCode;
}

List<Channel> parseM3u(String text) {
  final out = <Channel>[];
  final attr = RegExp(r'([\w-]+)="([^"]*)"');
  String name = '', group = '', logo = '', tvgId = '', tvgName = '';
  String? agent;

  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) continue;

    if (line.startsWith('#EXTINF')) {
      final a = <String, String>{};
      for (final m in attr.allMatches(line)) {
        a[m[1]!] = m[2]!;
      }
      final bare = line.replaceAll(attr, '');
      final i = bare.indexOf(',');
      name = i < 0 ? '' : bare.substring(i + 1).trim();
      group = a['group-title'] ?? '';
      logo = a['tvg-logo'] ?? '';
      tvgId = a['tvg-id'] ?? '';
      tvgName = a['tvg-name'] ?? '';
    } else if (line.startsWith('#EXTVLCOPT:http-user-agent=')) {
      agent = line.substring(line.indexOf('=') + 1);
    } else if (!line.startsWith('#')) {
      out.add(Channel(
        name: name.isEmpty ? 'کەناڵی نەناسراو' : name,
        url: line,
        group: group.isEmpty ? 'گشتی' : group,
        logo: logo,
        agent: agent,
        tvgId: tvgId,
        tvgName: tvgName,
      ));
      name = group = logo = tvgId = tvgName = '';
      agent = null;
    }
  }
  return out;
}

const all = 'هەموو', favs = 'دڵخوازەکان', recent = 'دوایین بینین';

const _base = 'https://iptv-org.github.io/iptv';

const builtIn = {
  'کوردی': 'languages/kur',
  'فیلم': 'categories/movies',
  'دۆکیومێنتاری': 'categories/documentary',
  'منداڵان': 'categories/kids',
  'کارتۆن': 'categories/animation',
  'سروشت و ئاژەڵ': 'categories/outdoor',
  'وەرزش': 'categories/sports',
  'هەواڵ': 'categories/news',
  'مۆسیقا': 'categories/music',
};

Future<List<Channel>> _fetch(String url) async {
  final r = await http
      .get(Uri.parse(url), headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36',
      })
      .timeout(const Duration(seconds: 25));
  if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
  return parseM3u(utf8.decode(r.bodyBytes, allowMalformed: true));
}

class TvController extends GetxController {
  final channels = <Channel>[].obs;
  final favorites = <String>{}.obs;
  final recents = <String>[].obs;
  final group = all.obs;
  final query = ''.obs;
  final loading = false.obs;
  final error = ''.obs;

  final visibleCache = <Channel>[].obs;
  final visibleDirty = true.obs;

  late SharedPreferences prefs;

  @override
  void onInit() {
    super.onInit();
    _start();
    // ✅ هەر کاتێک group یان query دەگۆڕدرێت، کاش dirty بکە
    ever(group, (_) => visibleDirty.value = true);
    ever(query, (_) => visibleDirty.value = true);
  }

  Future<void> _start() async {
    prefs = await SharedPreferences.getInstance();
    favorites.addAll(prefs.getStringList('fav') ?? []);
    recents.assignAll(prefs.getStringList('recent') ?? []);
    await load();
  }

  Future<void> load() async {
    loading.value = true;
    error.value = '';
    try {
      final list = <Channel>[];

      try {
        final local = await rootBundle.loadString('assets/kurdistan.m3u');
        list.addAll(parseM3u(local));
      } catch (_) {}

      var failed = false;
      final parts = await Future.wait(builtIn.entries.map((e) async {
        try {
          final items = await _fetch('$_base/${e.value}.m3u');
          return items
              .map((c) => Channel(
                    name: c.name,
                    url: c.url,
                    group: e.key,
                    logo: c.logo,
                    agent: c.agent,
                    tvgId: c.tvgId,
                    tvgName: c.tvgName,
                  ))
              .toList();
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

      if (failed && list.isEmpty) {
        error.value = 'هیچ لیستێک بارنەبوو، ئینتەرنێت بپشکنە';
      } else if (failed) {
        Get.snackbar('ئاگاداری', 'هەندێک لیست بارنەبوو',
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 2));
      }

      final seen = <String>{};
      list.retainWhere((c) => seen.add(c.url));
      channels.assignAll(list);

      visibleDirty.value = true;
    } finally {
      loading.value = false;
    }
  }

  Future<void> setSource(String url) async {
    await prefs.setString('source', url);
    await load();
  }

  List<String> get groups {
    final g = <String>{for (final c in channels) c.group}.toList()..sort();
    return [all, favs, recent, ...g];
  }

  List<Channel> computeVisible() {
    final g = group.value;
    final q = query.value.toLowerCase().trim();
    final favSet = favorites;
    final recentSet = recents.toSet();

    return channels.where((c) {
      final matchGroup = g == all ||
          (g == favs && favSet.contains(c.url)) ||
          (g == recent && recentSet.contains(c.url)) ||
          (g != favs && g != recent && c.group == g);
      if (!matchGroup) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.group.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) {
        final af = favSet.contains(a.url) ? 0 : 1;
        final bf = favSet.contains(b.url) ? 0 : 1;
        if (af != bf) return af - bf;
        return a.name.compareTo(b.name);
      });
  }

  void toggleFav(Channel c) {
    if (!favorites.remove(c.url)) favorites.add(c.url);
    prefs.setStringList('fav', favorites.toList());
    visibleDirty.value = true;
  }

  void addRecent(Channel c) {
    recents.remove(c.url);
    recents.insert(0, c.url);
    if (recents.length > 30) recents.removeRange(30, recents.length);
    prefs.setStringList('recent', recents.toList());
    visibleDirty.value = true;
  }

  Channel? byUrl(String url) =>
      channels.firstWhereOrNull((c) => c.url == url);

  void refreshVisible() {
    if (visibleDirty.value) {
      visibleCache.assignAll(computeVisible());
      visibleDirty.value = false;
    }
  }
}