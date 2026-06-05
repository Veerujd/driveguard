import 'package:flutter/material.dart';

class LuxuryBackground extends StatelessWidget {
  final Widget child;

  const LuxuryBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFAF8F5), // Light cream/off-white background
      ),
      child: child,
    );
  }
}
