import 'package:flutter/material.dart';

void main() => runApp(const TimeManagerApp());

class TimeManagerApp extends StatelessWidget {
  const TimeManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منظم الوقت',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2E3A8C)),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const periods = [
    ('الفترة الصباحية', '05:00 – 12:00', Color(0xFF98C5FF)),
    ('الفترة المسائية', '12:00 – 18:00', Color(0xFFC0ECAC)),
    ('الفترة الليلية', '18:00 – 22:00', Color(0xFFC0A0F6)),
    ('فترة النوم', '22:00 – 05:00', Color(0xFF9AACFF)),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('منظم الوقت')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (name, time, color) in periods)
            Card(
              color: color,
              child: ListTile(
                title: Text(name, style: const TextStyle(color: Colors.black)),
                subtitle: Text(time,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: Colors.black87)),
              ),
            ),
          const SizedBox(height: 24),
          const Text('نسخة تجريبية: إن ظهرت لك هذه الشاشة فطريق البناء يعمل.',
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
