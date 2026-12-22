import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';

class Track {
  final String id;
  final String title;
  final String artist;
  final String url;
  final bool isLocal;

  Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.url,
    this.isLocal = false,
  });

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: '${json['owner_id']}_${json['id']}',
      title: json['title'] ?? 'Без названия',
      artist: json['artist'] ?? 'Неизвестный',
      url: json['url'] ?? '',
    );
  }
}

class VkService {
  final String token;
  final Dio _dio = Dio();

  static const Map<String, String> headers = {
    'User-Agent':
        'KateMobileAndroid/56 lite-460 (Android 4.4.2; SDK 19; x86; unknown Android SDK built for x86; en)',
  };

  VkService(this.token);

  Future<dynamic> request(String method, [Map<String, String>? extra]) async {
    final params = <String, String>{
      'access_token': token,
      'v': '5.131',
      ...?extra,
    };
    final uri = Uri.https('https://vk.com', '/method/$method', params);
    final res = await http.get(uri, headers: headers);
    return json.decode(res.body)['response'];
  }

  List<Track> parseTracks(dynamic items) {
    if (items == null || items is! List) return [];
    return items
        .map((e) => Track.fromJson(e))
        .where((t) => t.url.isNotEmpty)
        .toList();
  }

  Future<Directory> getMusicDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final musicDir = Directory('${dir.path}/vk_downloads');
    if (!await musicDir.exists()) {
      await musicDir.create(recursive: true);
    }
    return musicDir;
  }

  Future<List<Track>> getOfflineTracks() async {
    final musicDir = await getMusicDir();
    final files = musicDir.listSync().whereType<File>().toList();
    return files.map((file) {
      final name = file.uri.pathSegments.last.replaceAll('.mp3', '');
      final parts = name.split(' - ');
      return Track(
        id: file.path,
        artist: parts.length > 1 ? parts[0] : 'Офлайн',
        title: parts.length > 1 ? parts.sublist(1).join(' - ') : name,
        url: file.path,
        isLocal: true,
      );
    }).toList();
  }

  Future<void> downloadTrack(Track track) async {
    if (track.isLocal || track.url.isEmpty) return;
    final musicDir = await getMusicDir();
    final safeName = '${track.artist} - ${track.title}'
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final path = '${musicDir.path}/$safeName.mp3';
    if (!File(path).existsSync()) {
      await _dio.download(track.url, path, options: Options(headers: headers));
    }
  }
}
