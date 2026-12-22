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

  Uri get _oauthUri => Uri.https('https://vk.com', '/authorize', {
        'client_id': '2685278',
        'scope': 'audio,offline,friends',
        'redirect_uri': 'https://vk.com',
        'display': 'mobile',
        'response_type': 'token',
        'v': '5.131',
      });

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
            if (url.startsWith('https://vk.com') ||
                url.startsWith('https://vk.com') ||
                url == 'https://vk.com' ||
                url == 'https://vk.com') {
              _controller.loadRequest(_oauthUri);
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
      ..loadRequest(_oauthUri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Вход в аккаунт ВК'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: 'Завершить вход',
            onPressed: () => _controller.loadRequest(_oauthUri),
          ),
        ],
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
