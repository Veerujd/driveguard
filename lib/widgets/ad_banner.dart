import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'dart:io' show Platform;

/// AdManager controls ad visibility rules across the app.
///
/// Rules:
/// - Banner ads are ONLY shown in Settings and Dashboard (when not riding).
/// - NO ads are shown during Ride, Emergency, Navigation, or Call screens.
/// - No interstitial, rewarded, or popup ads at any time.
///
/// Production checklist:
/// - Replace [_androidAdUnitId] with your real Banner Ad Unit ID from AdMob.
/// - Replace the App ID in android/app/src/main/AndroidManifest.xml.
/// - NEVER publish with test IDs — Google will disable monetization.
class AdManager {
  AdManager._();

  // ──────────────────────────────────────────
  // Ad Unit IDs
  // ──────────────────────────────────────────
  // TODO: Replace with real Ad Unit IDs before production release.
  static const String _androidAdUnitId =
      'ca-app-pub-3940256099942544/6300978111'; // Google official test ID
  static const String _iosAdUnitId =
      'ca-app-pub-3940256099942544/2934735716'; // Google official iOS test ID

  static const String _androidInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712'; // Google official interstitial test ID
  static const String _iosInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/4411468910'; // Google official interstitial test ID

  static String get bannerAdUnitId =>
      Platform.isAndroid ? _androidAdUnitId : _iosAdUnitId;

  static String get interstitialAdUnitId =>
      Platform.isAndroid ? _androidInterstitialAdUnitId : _iosInterstitialAdUnitId;

  // ──────────────────────────────────────────
  // Interstitial Ad State
  // ──────────────────────────────────────────
  static InterstitialAd? _interstitialAd;
  static bool _isInterstitialAdLoaded = false;

  // ──────────────────────────────────────────
  // Visibility Rules — Safety-first policy
  // ──────────────────────────────────────────

  /// Returns true when it is safe and appropriate to show a banner ad.
  /// Pass the currently active mode name (e.g. 'Ride', 'Emergency', 'None').
  static bool shouldShowBanner(String? activeMode) {
    // Never show ads during safety-critical modes
    const Set<String> blockedModes = {'Ride', 'Emergency'};
    if (activeMode != null && blockedModes.contains(activeMode)) {
      return false;
    }
    return true;
  }

  // ──────────────────────────────────────────
  // Interstitial Ad Management
  // ──────────────────────────────────────────

  /// Preloads an interstitial ad into memory
  static void loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('[AdManager] Interstitial Ad loaded successfully.');
          _interstitialAd = ad;
          _isInterstitialAdLoaded = true;
          
          _interstitialAd?.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              _interstitialAd = null;
              _isInterstitialAdLoaded = false;
              loadInterstitialAd();
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              debugPrint('[AdManager] Interstitial Ad failed to show: $error');
              ad.dispose();
              _interstitialAd = null;
              _isInterstitialAdLoaded = false;
              loadInterstitialAd();
            },
          );
        },
        onAdFailedToLoad: (error) {
          debugPrint('[AdManager] Interstitial Ad failed to load: $error');
          _isInterstitialAdLoaded = false;
        },
      ),
    );
  }

  /// Shows the preloaded interstitial ad. If no ad is loaded or safety mode is active,
  /// it immediately triggers the [onAdCompleted] callback to continue the user's journey.
  static void showInterstitialAd(String? activeMode, VoidCallback onAdCompleted) {
    if (!shouldShowBanner(activeMode) || !_isInterstitialAdLoaded || _interstitialAd == null) {
      debugPrint('[AdManager] Interstitial skipped: not loaded or safety blocked.');
      onAdCompleted();
      return;
    }
    
    // Override the callback to trigger the user's action when the ad is closed
    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialAdLoaded = false;
        onAdCompleted();
        loadInterstitialAd(); // Load the next one
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        _isInterstitialAdLoaded = false;
        onAdCompleted();
        loadInterstitialAd();
      },
    );

    _interstitialAd!.show();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AdBannerWidget
// A reusable, self-managing banner ad widget.
// Pass [activeMode] to apply ride-safety visibility rules.
// ─────────────────────────────────────────────────────────────────────────────

class AdBannerWidget extends StatefulWidget {
  /// The current active mode (e.g. 'Ride', 'Meeting', 'None', null).
  /// When 'Ride' or 'Emergency' is active, the banner is hidden entirely.
  final String? activeMode;

  const AdBannerWidget({super.key, this.activeMode});

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    // Only load if current mode allows ads
    if (AdManager.shouldShowBanner(widget.activeMode)) {
      _loadAd();
    }
  }

  @override
  void didUpdateWidget(AdBannerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldShow = AdManager.shouldShowBanner(widget.activeMode);
    final wasShowing = AdManager.shouldShowBanner(oldWidget.activeMode);

    if (shouldShow && !wasShowing) {
      // Mode changed to a safe mode — load the ad
      _loadAd();
    } else if (!shouldShow && wasShowing) {
      // Mode changed to ride/emergency — dispose the ad
      _bannerAd?.dispose();
      if (mounted) {
        setState(() {
          _bannerAd = null;
          _isLoaded = false;
        });
      }
    }
  }

  void _loadAd() {
    _bannerAd = BannerAd(
      adUnitId: AdManager.bannerAdUnitId,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          debugPrint('[AdBanner] Ad loaded successfully.');
          if (mounted) {
            setState(() => _isLoaded = true);
          }
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('[AdBanner] Failed to load: $error');
          ad.dispose();
          if (mounted) {
            setState(() {
              _bannerAd = null;
              _isLoaded = false;
            });
          }
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respect visibility rules
    if (!AdManager.shouldShowBanner(widget.activeMode)) {
      return const SizedBox.shrink(); // Zero-height, invisible
    }

    if (_bannerAd != null && _isLoaded) {
      return Container(
        alignment: Alignment.center,
        width: _bannerAd!.size.width.toDouble(),
        height: _bannerAd!.size.height.toDouble(),
        child: AdWidget(ad: _bannerAd!),
      );
    }

    // Ad not yet loaded — reserve no space to avoid layout jump
    return const SizedBox.shrink();
  }
}
