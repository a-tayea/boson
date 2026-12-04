import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_theme.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: bosonTheme,
      themeMode: ThemeMode.light,
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
          child: Align(
            alignment: AlignmentDirectional.center,
            child: Text('Hello World!'),
          ),
        ),
      ),
    );
  }
}
