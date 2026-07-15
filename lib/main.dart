import 'package:flutter/material.dart';
import 'package:image_picker_windows/image_picker_windows.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;
import 'onboarding_page.dart';

void main() {
  if (!kIsWeb && Platform.isWindows) {
    ImagePickerWindows.registerWith();
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RealMoney',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00B074), // Emerald Green
          primary: const Color(0xFF00B074),
          secondary: const Color(0xFFFFA800), // Gold
          background: const Color(0xFFF9FBF9), // Soft white
        ),
        scaffoldBackgroundColor: const Color(0xFFF9FBF9),
        fontFamily: 'sans-serif', // Clean modern default sans-serif font
      ),
      home: const OnboardingPage(),
    );
  }
}
