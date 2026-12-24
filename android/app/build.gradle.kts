import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.ampedplayer.amped"
    // What flutter_local_notifications asks for; Flutter's own is lower. It
    // changes nothing on the device, which goes by targetSdk.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs it.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ampedplayer.amped"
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

    // The key releases are signed with. Android only installs an update signed
    // like the app it replaces, so the key must never change.
    // Each setting is an environment variable, as CI sets them, or else a line
    // in android/key.properties, which Git ignores.
    val keyProperties = Properties()
    val keyPropertiesFile = rootProject.file("key.properties")
    if (keyPropertiesFile.exists()) {
        keyPropertiesFile.reader().use { keyProperties.load(it) }
    }

    fun signingSetting(variable: String, property: String): String? =
        System.getenv(variable)?.takeUnless { it.isEmpty() }
            ?: keyProperties.getProperty(property)?.takeUnless { it.isEmpty() }

    val keystore = signingSetting("ANDROID_KEYSTORE", "storeFile")
    if (keystore != null) {
        signingConfigs {
            create("release") {
                storeFile = file(keystore)
                storePassword =
                    signingSetting("ANDROID_KEYSTORE_PASSWORD", "storePassword")
                keyAlias =
                    signingSetting("ANDROID_KEY_ALIAS", "keyAlias") ?: "amped"
                // keytool's default (PKCS12) keystore gives the key the
                // keystore's own password.
                keyPassword =
                    signingSetting("ANDROID_KEY_PASSWORD", "keyPassword")
                        ?: storePassword
            }
        }
    }

    // The APK people install themselves updates itself, which takes a
    // permission Google Play restricts: its bundle goes without.
    val forPlay =
        gradle.startParameter.taskNames.any {
            it.substringAfterLast(':').startsWith("bundle")
        }
    if (!forPlay) {
        sourceSets.getByName("release") {
            manifest.srcFile("src/sideload/AndroidManifest.xml")
        }
    }

    buildTypes {
        release {
            // Without the key, the debug one, so `flutter run --release` works.
            signingConfig =
                signingConfigs.findByName("release")
                    ?: signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
