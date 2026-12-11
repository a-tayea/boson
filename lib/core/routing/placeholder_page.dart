import 'package:flutter/material.dart';

/// A titled stand-in for a screen that a later milestone fills in.
class PlaceholderPage extends StatelessWidget {
  /// Creates a page whose only content is [title].
  const PlaceholderPage({required this.title, super.key});

  /// Localized name of the future screen.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: Center(child: Text(title)));
  }
}
