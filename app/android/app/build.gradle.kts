plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val productionStore = providers.environmentVariable("HISAAB_KEYSTORE_PATH").orNull
val productionAlias = providers.environmentVariable("HISAAB_KEY_ALIAS").orNull
val productionStorePassword = providers.environmentVariable("HISAAB_KEYSTORE_PASSWORD").orNull
val productionKeyPassword = providers.environmentVariable("HISAAB_KEY_PASSWORD").orNull
val productionSigningReady = listOf(productionStore, productionAlias, productionStorePassword, productionKeyPassword).all { !it.isNullOrBlank() }

gradle.taskGraph.whenReady {
    if (!productionSigningReady && allTasks.any { it.project.path == ":app" && it.name.contains("release", ignoreCase = true) }) {
        throw GradleException("Release signing is required. Supply the four HISAAB_KEYSTORE signing environment variables.")
    }
}

android {
    namespace = "app.hisaab.hisaab"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.hisaab.hisaab"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["hisaabAppLabel"] = "Hisaab"
    }

    signingConfigs {
        if (productionSigningReady) {
            create("production") {
                storeFile = file(productionStore!!)
                storePassword = productionStorePassword
                keyAlias = productionAlias
                keyPassword = productionKeyPassword
            }
        }
    }

    buildTypes {
        debug {
            val reviewBuild = providers.environmentVariable("HISAAB_REVIEW_BUILD").orNull == "true"
            applicationIdSuffix = if (reviewBuild) ".alpha.review" else ".alpha"
            manifestPlaceholders["hisaabAppLabel"] = if (reviewBuild) "Hisaab Review" else "Hisaab Alpha"
            versionNameSuffix = "-alpha"
        }
        release {
            manifestPlaceholders["hisaabAppLabel"] = "Hisaab"
            if (productionSigningReady) signingConfig = signingConfigs.getByName("production")
            isMinifyEnabled = true
            isShrinkResources = true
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
