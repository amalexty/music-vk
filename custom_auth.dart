import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VkAuthScreen extends StatefulWidget {
  final VoidCallback onSuccess;
  const VkAuthScreen({super.key, required this.onSuccess});

  @override
  State<VkAuthScreen> createState() => _VkAuthScreenState();
}

class _VkAuthScreenState extends State<VkAuthScreen> {
  late final WebViewController _controller;

  String get _oauthUrl {
    const scheme = 'https://';
    const host = 'https://vk.com';
    const path = '/authorize?client_id=2685278&scope=audio,offline,friends&redirect_uri=';
    const redir = 'https://vk.com';
    const tail = '&display=mobile&response_type=token&v=5.131';
    return scheme + host + path + redir + tail;
  }

  Future<void> _tryExtractToken(String url) async {
    if (url.contains('access_token=')) {
      final fixedUrl = url.replaceFirst('#', '?');
      final uri = Uri.parse(fixedUrl);
      final token = uri.queryParameters['access_token'];
      final userId = uri.queryParameters['user_id'];
      if (token != null && token.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('vk_token', token);
        if (userId != null) {
          await prefs.setString('vk_user_id', userId);
        }
        widget.onSuccess();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            await _tryExtractToken(url);
            if (url.contains('https://vk.com') || url.contains('https://vk.com')) {
              _controller.loadRequest(Uri.parse(_oauthUrl));
            }
          },
          onNavigationRequest: (NavigationRequest request) async {
            if (request.url.contains('access_token=')) {
              await _tryExtractToken(request.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(_oauthUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Вход в аккаунт ВК'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить окно входа',
            onPressed: () => _controller.loadRequest(Uri.parse(_oauthUrl)),
          ),
        ],
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
