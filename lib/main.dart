import 'package:flutter/material.dart';
import 'pages/home_page.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const HomeMediApp());
}

class HomeMediApp extends StatelessWidget {
  const HomeMediApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Home Pharmacy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF004ac6),
          primary: const Color(0xFF004ac6),
          secondary: const Color(0xFF006e2d),
          tertiary: const Color(0xFFae0010),
          surface: const Color(0xFFf7f9fb),
          error: const Color(0xFFba1a1a),
        ),
        scaffoldBackgroundColor: const Color(0xFFf7f9fb),
      ),
      home: const HomePage(),
    );
  }
}
