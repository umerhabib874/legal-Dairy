plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.example.dailydiaryfirebase"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // 1. ENABLE DESUGARING HERE
        isCoreLibraryDesugaringEnabled = true

        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.example.dailydiaryfirebase"

        // 2. INCREASE MIN SDK (Notifications often require at least 21)
        minSdk = flutter.minSdkVersion

        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
dependencies {
    // 3. ADD THIS LINE AT THE BOTTOM
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.3")
}
