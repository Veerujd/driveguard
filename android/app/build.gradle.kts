plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.driveguard"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID
        applicationId = "com.example.driveguard"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // ── Size Reduction: Only include the languages your app uses ──
        // Add more locales if you add translated strings (e.g. "en", "kn" for Kannada)
        resourceConfigurations += listOf("en")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config before publishing to Play Store
            signingConfig = signingConfigs.getByName("debug")

            // ── Size Reduction: Enable R8 code shrinking & obfuscation ──
            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }

        debug {
            // Keep debug fast — no shrinking
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    // Removed explicit ABI splits configuration because Flutter handles this natively.
    // Use `flutter build apk --split-per-abi` or `flutter build appbundle` for size reduction.
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}

flutter {
    source = "../.."
}
