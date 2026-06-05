import 'package:flutter/material.dart';

class PremiumBackground extends StatelessWidget {
  final Widget child;

  const PremiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF051F20),
        image: DecorationImage(
          image: AssetImage('assets/landscape_bg.png'),
          fit: BoxFit.cover,
        ),
      ),
      child: child,
    );
  }
}
