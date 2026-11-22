plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.f1ow.slike.app"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.f1ow.slike.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = System.getenv("F1OW_VERSION_CODE")?.toIntOrNull() ?: 10
        versionName = System.getenv("F1OW_VERSION_NAME") ?: "1.0.0"
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // The ics-openvpn engine runs as a separate process and loads
    // libopenvpn.so/libovpnexec.so from the native library directory, so the
    // native libraries must be extracted on install instead of page-aligned
    // inside the APK.
    packaging {
        jniLibs {
            useLegacyPackaging = true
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

dependencies {
    // Bundled strongSwan engine for IPSec / IKEv2 (same charon build the
    // official FlowVPN app ships). Vendored because AGP 9 refuses to apply a
    // Kotlin plugin to a module living outside the project root.
    api(project(":ikev2"))
    // Official WireGuard userspace tunnel library (GoBackend + config parser).
    implementation("com.wireguard.android:tunnel:1.0.20260102")
}
