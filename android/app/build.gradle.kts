import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Android needs an ever-growing versionCode, but the build number restarts
// at 1 for every calendar version (26.10.2+1). Derive it from the version:
// 26.10.2+1 -> 26100201 (at most 99 builds per version).
fun heftpilotVersionCode(name: String, build: Int): Int {
    val teile = name.split(".").map { it.toInt() }.toMutableList()
    while (teile.size < 3) teile.add(0)
    return (teile[0] * 10000 + teile[1] * 100 + teile[2]) * 100 + build
}

// Release signing: android/key.properties (not in the repository; written
// by the build service) with keyAlias, keyPassword, storeFile, storePassword.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "de.mistit.heftpilot"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "de.mistit.heftpilot"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = heftpilotVersionCode(flutter.versionName, flutter.versionCode)
        versionName = flutter.versionName
        ndk {
            abiFilters += listOf("armeabi-v7a", "arm64-v8a")
        }
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        debug {
            // debug builds install next to the Play version (own data)
            applicationIdSuffix = ".dev"
        }
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }

    dependenciesInfo {
        // no dependency metadata in APKs and app bundles
        includeInApk = false
        includeInBundle = false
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
    // FileProvider: the camera app writes photos for the parents' account
    implementation("androidx.core:core:1.13.1")
}
