import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'services/background_worker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BackgroundWorker.register15MinSync();
  runApp(const WeatherClearApp());
}

class WeatherClearApp extends StatelessWidget {
  const WeatherClearApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather Clear',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
      ),
      // Mobile-first framing: full-bleed on phones, sleek 412px phone viewport when opened in a desktop browser
      builder: (context, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 500) {
              return child ?? const SizedBox.shrink();
            }
            return ColoredBox(
              color: const Color(0xFF070A10),
              child: Center(
                child: Container(
                  width: 412,
                  height: constraints.maxHeight.clamp(680.0, 880.0),
                  margin: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(38),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x88000000),
                        blurRadius: 48,
                        offset: Offset(0, 20),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: child,
                ),
              ),
            );
          },
        );
      },
      home: const HomeShell(),
    );
  }
}
