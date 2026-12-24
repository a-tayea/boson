import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

fun keystoreProperty(name: String): String? =
    keystoreProperties.getProperty(name)?.trim()?.takeIf { it.isNotEmpty() }

fun missingReleaseSigningReason(): String? {
    if (!keystorePropertiesFile.exists()) {
        return "Release signing requires android/key.properties."
    }
    val required = listOf("storePassword", "keyPassword", "keyAlias", "storeFile")
    val missing = required.filter { keystoreProperty(it) == null }
    if (missing.isNotEmpty()) {
        return "Release signing is missing ${missing.joinToString(" and ")} in key.properties."
    }
    val store = file(keystoreProperty("storeFile")!!)
    if (!store.isFile) {
        return "Release signing keystore file is missing."
    }
    return null
}

fun isReleasePackagingTask(taskName: String): Boolean {
    val name = taskName.substringAfterLast(':')
    if (!name.contains("Release") || name.contains("Debug") || name.contains("Profile")) {
        return false
    }
    return name.startsWith("assemble") ||
        name.startsWith("bundle") ||
        name.startsWith("install") ||
        name.startsWith("package") ||
        name.startsWith("sign")
}

android {
    namespace = "io.github.atayea.boson"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.atayea.boson"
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

    signingConfigs {
        if (missingReleaseSigningReason() == null) {
            create("release") {
                keyAlias = keystoreProperty("keyAlias")
                keyPassword = keystoreProperty("keyPassword")
                storePassword = keystoreProperty("storePassword")
                storeFile = file(keystoreProperty("storeFile")!!)
            }
        }
    }

    buildTypes {
        release {
            if (missingReleaseSigningReason() == null) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

gradle.taskGraph.whenReady {
    if (allTasks.any { isReleasePackagingTask(it.name) }) {
        val reason = missingReleaseSigningReason()
        if (reason != null) {
            throw GradleException(reason)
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
