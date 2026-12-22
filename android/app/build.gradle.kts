import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing key (upload key for Play App Signing). android/key.properties is git-ignored and holds
// storeFile, storePassword, keyAlias, keyPassword; the keystore itself lives outside the repo.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) keystorePropertiesFile.inputStream().use { load(it) }
}
// A release build without the key fails here instead of quietly falling back to the debug key.
if (!keystorePropertiesFile.exists() && gradle.startParameter.taskNames.any { it.contains("Release") }) {
    throw GradleException("android/key.properties is missing: release builds need the upload key (docs/ENVIRONMENTS.md).")
}

android {
    namespace = "com.couple.couple"
    // flutter_local_notifications (daily reminders) needs at least 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (java.time on older Android).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.twogether.app"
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

    // Two environments, each with its own Firebase project (see docs/ENVIRONMENTS.md).
    // The Google Services plugin picks android/app/src/<flavor>/google-services.json, and there is
    // deliberately NO file at android/app/google-services.json, so a flavor without its own file fails the
    // build instead of silently using another project's.
    flavorDimensions += "env"
    productFlavors {
        create("prod") {
            dimension = "env"
            manifestPlaceholders["appName"] = "Twogether"
        }
        create("dev") {
            dimension = "env"
            // namespace stays com.couple.couple (Kotlin package and widget class path); only the installed id changes.
            applicationId = "com.twogether.app.dev"
            versionNameSuffix = "-dev"
            manifestPlaceholders["appName"] = "Twogether Dev"
        }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            // Keep rules for plugins that need them (flutter_callkit_incoming).
            proguardFiles("proguard-rules.pro")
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
    // DoodleMessagingService.kt extends the Firebase plugin's service. Same BoM version as firebase_core
    // (android/gradle.properties there), so it resolves to the library the plugin already uses.
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-messaging")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
