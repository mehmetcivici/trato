plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Görünen ad + paket kimliği tek yerden: app/tool/brand.xcconfig (`ANAHTAR = değer` satırları).
val brand: Map<String, String> =
    file("../../tool/brand.xcconfig").readLines()
        .mapNotNull { Regex("""^\s*([A-Z_]+)\s*=\s*(.*?)\s*$""").find(it) }
        .associate { it.groupValues[1] to it.groupValues[2] }

android {
    // Kotlin kaynak paketi (MainActivity); mağaza kimliği değil, ad değişince değişmesi gerekmez.
    namespace = "app.trato.client"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = brand.getValue("APP_BUNDLE_ID")
        manifestPlaceholders["appLabel"] = brand.getValue("APP_DISPLAY_NAME")
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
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
