# ============================================================
# DriveGuard – ProGuard Rules
# ============================================================
# R8 / ProGuard strips unused code & obfuscates class names
# to reduce APK size. These rules protect the libraries that
# use reflection or JNI and would break if stripped/renamed.
# ============================================================

# ── Flutter Engine ──────────────────────────────────────────
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ── Google Mobile Ads ───────────────────────────────────────
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.ads.** { *; }

# ── SQLite / SQFlite ────────────────────────────────────────
-keep class com.tekartik.sqflite.** { *; }

# ── Geolocator ──────────────────────────────────────────────
-keep class com.baseflow.geolocator.** { *; }

# ── Flutter Background Service ──────────────────────────────
-keep class id.flutter.flutter_background_service.** { *; }

# ── Flutter Local Notifications ─────────────────────────────
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# ── Permission Handler ──────────────────────────────────────
-keep class com.baseflow.permissionhandler.** { *; }

# ── Flutter TTS ─────────────────────────────────────────────
-keep class com.tundralabs.fluttertts.** { *; }

# ── Flutter Blue Plus (BLE) ─────────────────────────────────
-keep class com.boskokg.flutter_blue_plus.** { *; }

# ── General: Preserve annotated classes & enums ─────────────
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes SourceFile,LineNumberTable
-keep enum * { *; }

# ── Suppress common warnings from third-party libs ──────────
-dontwarn com.google.android.gms.**
-dontwarn javax.annotation.**
