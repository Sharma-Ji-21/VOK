import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:teamvok/screens/homeScreen.dart';
import 'package:teamvok/services/geminiService.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const VOKApp());
}

class VOKApp extends StatelessWidget {
  const VOKApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "VOK",
      debugShowCheckedModeBanner: false,
      home: const HomeScreen(),
    );
  }
}
