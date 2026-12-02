import java.util.Base64

plugins {
    id("com.android.application")
    // Google services Gradle plugin (Firebase config from google-services.json).
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The in-app debug console ships in every build except app bundles, which go
// to the Play Store. Dart can't tell an APK from a bundle, so bundles turn it
// off with --dart-define=STORE_BUILD=true; fail fast when it's missing.
val isBundleBuild = gradle.startParameter.taskNames.any {
    it.substringAfterLast(':').startsWith("bundle")
}
if (isBundleBuild) {
    val dartDefines = (findProperty("dart-defines") as String?)
        ?.split(",")
        ?.map { String(Base64.getDecoder().decode(it)) }
        .orEmpty()
    if ("STORE_BUILD=true" !in dartDefines) {
        throw GradleException(
            "App bundles must be built with --dart-define=STORE_BUILD=true " +
                "so the in-app debug console is left out.",
        )
    }
}

android {
    namespace = "yatrix.mobile.com"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Must match the package registered in Firebase (google-services.json).
        applicationId = "yatrix.mobile.com"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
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

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
