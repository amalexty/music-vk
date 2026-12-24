import 'package:flutter/material.dart';
import 'custom_auth.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Music VK',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: VkAuthScreen(onSuccess: () {}),
    );
  }
}