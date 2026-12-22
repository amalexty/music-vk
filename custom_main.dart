import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'custom_api.dart';
import 'custom_auth.dart';

void main() => runApp(const VkMusicApp());

class VkMusicApp extends StatelessWidget {
  const VkMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VK Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        primaryColor: const Color(0xFF0077FF),
        scaffoldBackgroundColor: const Color(0xFF141414),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF1E1E1E)),
      ),
      home: const RootScreen(),
    );
  }
}

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});
  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  String? _token;
  String? _userId;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _token = prefs.getString('vk_token');
      _userId = prefs.getString('vk_user_id');
      _checking = false;
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    setState(() {
      _token = null;
      _userId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_token == null) return VkAuthScreen(onSuccess: _checkAuth);
    return MainPlayerScreen(token: _token!, userId: _userId ?? '', onLogout: _logout);
  }
}

class MainPlayerScreen extends StatefulWidget {
  final String token;
  final String userId;
  final VoidCallback onLogout;
  const MainPlayerScreen({super.key, required this.token, required this.userId, required this.onLogout});
  @override
  State<MainPlayerScreen> createState() => _MainPlayerScreenState();
}

class _MainPlayerScreenState extends State<MainPlayerScreen> {
  int _tabIndex = 0;
  final AudioPlayer _player = AudioPlayer();
  late final VkService _vk;

  List<Track> _myTracks = [];
  List<dynamic> _playlists = [];
  List<Track> _recsTracks = [];
  List<Track> _popularTracks = [];
  List<dynamic> _friends = [];
  List<Track> _offlineTracks = [];

  Track? _currentTrack;
  bool _loading = true;
  String? _statusText;

  @override
  void initState() {
    super.initState();
    _vk = VkService(widget.token);
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final audio = await _vk.request('audio.get', {'count': '200'});
      _myTracks = _vk.parseTracks(audio?['items']);
      if (widget.userId.isNotEmpty) {
        final pl = await _vk.request('audio.getPlaylists', {'owner_id': widget.userId, 'count': '50'});
        _playlists = pl?['items'] ?? [];
      }
      final recs = await _vk.request('audio.getRecommendations', {'count': '50'});
      _recsTracks = _vk.parseTracks(recs?['items']);
      final pop = await _vk.request('audio.getPopular', {'count': '50'});
      _popularTracks = _vk.parseTracks(pop);
      final fr = await _vk.request('friends.get', {'fields': 'photo_100', 'order': 'hints'});
      _friends = fr?['items'] ?? [];
      _offlineTracks = await _vk.getOfflineTracks();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }
  Future<void> _play(Track track) async {
    try {
      if (_currentTrack?.id == track.id) {
        _player.playing ? await _player.pause() : await _player.play();
      } else {
        setState(() => _currentTrack = track);
        if (track.isLocal) {
          await _player.setFilePath(track.url);
        } else {
          await _player.setUrl(track.url, headers: VkService.headers);
        }
        await _player.play();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e')));
    }
  }

  Future<void> _downloadMany(List<Track> tracks) async {
    final list = tracks.where((t) => !t.isLocal && t.url.isNotEmpty).toList();
    for (int i = 0; i < list.length; i++) {
      if (!mounted) break;
      setState(() => _statusText = 'Скачивание ${i + 1} из ${list.length}: ${list[i].title}');
      try {
        await _vk.downloadTrack(list[i]);
      } catch (_) {}
    }
    _offlineTracks = await _vk.getOfflineTracks();
    if (mounted) {
      setState(() => _statusText = null);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Загрузка завершена')));
    }
  }

  void _openCollection(String title, String ownerId, {String? albumId}) async {
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
    final params = {'owner_id': ownerId, 'count': '200'};
    if (albumId != null) params['album_id'] = albumId;
    final res = await _vk.request('audio.get', params);
    if (!mounted) return;
    Navigator.pop(context);

    final items = _vk.parseTracks(res?['items']);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: [
              if (items.isNotEmpty)
                IconButton(icon: const Icon(Icons.download_for_offline), onPressed: () => _downloadMany(items)),
            ],
          ),
          body: items.isEmpty ? const Center(child: Text('Аудиозаписи скрыты или пусты')) : _trackList(items),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Моя музыка', 'Рекомендации', 'Чарты', 'Друзья', 'Офлайн'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          if (_tabIndex == 0 && _myTracks.isNotEmpty)
            IconButton(icon: const Icon(Icons.download_for_offline), onPressed: () => _downloadMany(_myTracks)),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
          IconButton(icon: const Icon(Icons.logout), onPressed: widget.onLogout),
        ],
      ),
      body: Column(
        children: [
          if (_statusText != null)
            Container(width: double.infinity, color: const Color(0xFF0077FF), padding: const EdgeInsets.all(8), child: Text(_statusText!, style: const TextStyle(fontSize: 12))),
          Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _buildTab()),
          if (_currentTrack != null) _miniPlayer(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF1E1E1E),
        selectedItemColor: const Color(0xFF529EF4),
        unselectedItemColor: Colors.grey,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.music_note), label: 'Моя'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: 'Реки'),
          BottomNavigationBarItem(icon: Icon(Icons.trending_up), label: 'Чарты'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Друзья'),
          BottomNavigationBarItem(icon: Icon(Icons.download_done), label: 'Офлайн'),
        ],
      ),
    );
  }

  Widget _buildTab() {
    switch (_tabIndex) {
      case 0:
        return Column(
          children: [
            if (_playlists.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  itemCount: _playlists.length,
                  itemBuilder: (_, i) {
                    final pl = _playlists[i];
                    return GestureDetector(
                      onTap: () => _openCollection(pl['title'] ?? 'Плейлист', pl['owner_id'].toString(), albumId: pl['id'].toString()),
                      child: Container(
                        width: 130,
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFF252525), borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(Icons.album, color: Color(0xFF529EF4)),
                            Text(pl['title'] ?? 'Плейлист', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            Expanded(child: _trackList(_myTracks)),
          ],
        );
      case 1: return _trackList(_recsTracks);
      case 2: return _trackList(_popularTracks);
      case 3:
        return ListView.builder(
          itemCount: _friends.length,
          itemBuilder: (_, i) {
            final f = _friends[i];
            final name = '${f['first_name']} ${f['last_name']}';
            return ListTile(
              leading: CircleAvatar(backgroundImage: f['photo_100'] != null ? NetworkImage(f['photo_100']) : null, child: f['photo_100'] == null ? const Icon(Icons.person) : null),
              title: Text(name),
              onTap: () => _openCollection(name, f['id'].toString()),
            );
          },
        );
      case 4: return _offlineTracks.isEmpty ? const Center(child: Text('Нет скачанных треков')) : _trackList(_offlineTracks);
      default: return const SizedBox();
    }
  }

  Widget _trackList(List<Track> tracks) {
    return ListView.builder(
      itemCount: tracks.length,
      itemBuilder: (_, i) {
        final t = tracks[i];
        final isPlaying = _currentTrack?.id == t.id;
        return ListTile(
          leading: Icon(isPlaying ? Icons.equalizer : Icons.music_note, color: isPlaying ? const Color(0xFF529EF4) : Colors.grey),
          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isPlaying ? const Color(0xFF529EF4) : Colors.white)),
          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: t.isLocal
              ? IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () async { await File(t.url).delete(); _offlineTracks = await _vk.getOfflineTracks(); setState(() {}); })
              : IconButton(icon: const Icon(Icons.download), onPressed: () => _downloadMany([t])),
          onTap: () => _play(t),
        );
      },
    );
  }

  Widget _miniPlayer() {
    return Container(
      color: const Color(0xFF222224),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (_, snap) {
              final pos = snap.data ?? Duration.zero;
              final dur = _player.duration ?? Duration.zero;
              return Slider(
                min: 0,
                max: dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1,
                value: pos.inMilliseconds.toDouble().clamp(0, dur.inMilliseconds.toDouble()),
                onChanged: (v) => _player.seek(Duration(milliseconds: v.toInt())),
              );
            },
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_currentTrack!.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(_currentTrack!.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (_, snap) {
                  final playing = snap.data?.playing ?? false;
                  return IconButton(
                    iconSize: 36,
                    icon: Icon(playing ? Icons.pause_circle : Icons.play_circle),
                    color: const Color(0xFF529EF4),
                    onPressed: () => playing ? _player.pause() : _player.play(),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
