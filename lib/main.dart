import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ScreenFlowApp());
}

class ScreenFlowApp extends StatelessWidget {
  const ScreenFlowApp({super.key});

  static const Color accent = Color(0xFF77E4D2);
  static const Color background = Color(0xFF090D12);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScreenFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          surface: const Color(0xFF111820),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
