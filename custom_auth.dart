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

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) async {
            if (request.url.startsWith('https://vk.com')) {
              final uri = Uri.parse(request.url.replaceFirst('#', '?'));
              final token = uri.queryParameters['access_token'];
              final userId = uri.queryParameters['user_id'];
              if (token != null) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('vk_token', token);
                if (userId != null) await prefs.setString('vk_user_id', userId);
                widget.onSuccess();
                return NavigationDecision.prevent;
              }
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
      appBar: AppBar(title: const Text('Вход в аккаунт ВК')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
