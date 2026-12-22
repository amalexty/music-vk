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

  final String _authUrl =
      'https://vk.com';

  Future<void> _checkUrlForToken(String url) async {
    if (url.contains('access_token=')) {
      final uri = Uri.parse(url.replaceFirst('#', '?'));
      final token = uri.queryParameters['access_token'];
      final userId = uri.queryParameters['user_id'];
      if (token != null && token.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('vk_token', token);
        if (userId != null) await prefs.setString('vk_user_id', userId);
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
            await _checkUrlForToken(url);
            // Если после логина ВК перекинул в меню или ленту, возвращаем на выдачу токена
            if (url.startsWith('https://vk.com') ||
                url.startsWith('https://vk.com')) {
              _controller.loadRequest(Uri.parse(_authUrl));
            }
          },
          onNavigationRequest: (NavigationRequest request) async {
            if (request.url.contains('access_token=')) {
              await _checkUrlForToken(request.url);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(_authUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Вход в аккаунт ВК'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Получить доступ',
            onPressed: () => _controller.loadRequest(Uri.parse(_authUrl)),
          ),
        ],
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
