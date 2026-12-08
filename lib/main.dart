// PLACEHOLDER, OWNED BY PERSON B, who replaces it with the real app shell.
import 'package:flutter/material.dart';

void main() => runApp(const JumpApp());

class JumpApp extends StatelessWidget {
  const JumpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'JUMP',
      home: Scaffold(
        backgroundColor: Color(0xFF1A1C2C),
        body: Center(
          child: Text(
            'JUMP\nskeleton',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'PressStart2P', color: Color(0xFFFFCD75)),
          ),
        ),
      ),
    );
  }
}
