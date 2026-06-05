import 'package:flutter/material.dart';
import 'package:personalproxy/screens/main_navigation.dart';
import 'package:personalproxy/screens/login_screen.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:flutter_animate/flutter_animate.dart';


class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    // Navigate after 3.5 seconds to allow the luxurious animation to play out
    Future.delayed(const Duration(milliseconds: 3500), () async {
      if (mounted) {
        final isLoggedIn = await DatabaseHelper.instance.isUserLoggedIn();
        
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => 
              isLoggedIn ? const MainNavigation() : const LoginScreen(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 800),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LuxuryBackground(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Premium App Icon Animation
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1D263B).withOpacity(0.15),
                      blurRadius: 40,
                      spreadRadius: 10,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    fit: BoxFit.cover,
                  ),
                ),
              )
              .animate()
              .scale(
                duration: 1200.ms, 
                curve: Curves.elasticOut, 
                begin: const Offset(0.0, 0.0), 
                end: const Offset(1.0, 1.0)
              )
              .slideY(
                begin: 0.5, 
                end: 0, 
                duration: 800.ms, 
                curve: Curves.easeOutQuart
              ),

              const SizedBox(height: 40),

              // Title Animation
              const Text(
                'PERSONALPROXY',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                  color: Color(0xFF1D263B),
                  fontFamily: 'serif',
                ),
              )
              .animate(delay: 600.ms)
              .fadeIn(duration: 600.ms)
              .slideY(begin: 0.5, end: 0, duration: 600.ms, curve: Curves.easeOutQuint),

              const SizedBox(height: 12),

              // Subtitle Animation
              const Text(
                'Smart Personal Proxy',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFFD2B48C), // Beige accent
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                ),
              )
              .animate(delay: 900.ms)
              .fadeIn(duration: 600.ms)
              .slideY(begin: 0.5, end: 0, duration: 600.ms, curve: Curves.easeOutQuint),

              const SizedBox(height: 64),

              // Loading Indicator Animation
              const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD2B48C)),
                ),
              )
              .animate(delay: 1500.ms)
              .fadeIn(duration: 800.ms),
            ],
          ),
        ),
      ),
    );
  }
}
