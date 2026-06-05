import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:personalproxy/services/background_service.dart';
import 'package:personalproxy/services/notification_service.dart';
import 'package:personalproxy/screens/splash_screen.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:personalproxy/services/quick_toggle_service.dart';

import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Set system navigation/status bar styles
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ModeManager()),
      ],
      child: const MyApp(),
    ),
  );

  // Initialize heavy services asynchronously after runApp 
  // so they do not block the initial splash screen from rendering.
  _initializeServices();
}

late AppLifecycleListener _appLifecycleListener;

Future<void> _initializeServices() async {
  // Initialize SQLite Database Helper
  await DatabaseHelper.instance.database;

  // Initialize Notification Service
  await NotificationService.instance.initialize();

  // Initialize Background Service
  await initializeBackgroundService();

  // Initialize Quick Toggles method channel
  QuickToggleService.initialize();

  // Track app lifecycle
  _appLifecycleListener = AppLifecycleListener(
    onResume: () => FlutterBackgroundService().invoke('app_foreground'),
    onPause: () => FlutterBackgroundService().invoke('app_background'),
    onHide: () => FlutterBackgroundService().invoke('app_background'),
  );

  // Initialize Google Mobile Ads
  await MobileAds.instance.initialize();
  AdManager.loadInterstitialAd();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Ride Assistant',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFF235347), // Medium green
        scaffoldBackgroundColor: Colors.transparent, // Transparent for PremiumBackground
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF235347),
          secondary: Color(0xFF8EB69B),
          surface: Colors.white,
          background: Colors.transparent,
          error: Colors.redAccent,
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, color: Colors.white),
          headlineMedium: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, color: Colors.white),
          titleLarge: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, color: Colors.white),
          bodyLarge: TextStyle(fontFamily: 'Outfit', color: Colors.white),
          bodyMedium: TextStyle(fontFamily: 'Outfit', color: Color(0xFFDAF1DE)), // Pale green text
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Colors.white),
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: ZoomPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Color(0xFFDAF1DE),
          selectedItemColor: Color(0xFF051F20),
          unselectedItemColor: Color(0xFF8EB69B),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
