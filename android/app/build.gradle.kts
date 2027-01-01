plugins { id("com.android.application") }

// Unreal (Gold) on OldUnreal 227 for Android: the glibc engine inside the app (docs/ANDROID.md).
// Release signing: a keystore outside the repository (default ~/.config/unreal227-android/release.jks, its password in release.pass next
// to it; or UE_RELEASE_KEYSTORE / UE_RELEASE_PASSFILE). Without it, assembleRelease builds an unsigned APK.
val releaseKeystore = file(System.getenv("UE_RELEASE_KEYSTORE") ?: "${System.getProperty("user.home")}/.config/unreal227-android/release.jks")
val releasePassFile = file(System.getenv("UE_RELEASE_PASSFILE") ?: "${releaseKeystore.parent}/release.pass")

android {
    namespace = "org.realgamers.unreal"
    compileSdk = 35
    buildToolsVersion = "35.0.0"
    ndkVersion = "27.2.12479018"
    defaultConfig {
        applicationId = "org.realgamers.unreal"
        minSdk = 29
        targetSdk = 34
        versionCode = (project.findProperty("ueVersionCode") as String? ?: "1").toInt()
        versionName = project.findProperty("ueVersionName") as String? ?: "0.0.0-dev"
    }
    signingConfigs {
        if (releaseKeystore.isFile && releasePassFile.isFile) create("release") {
            storeFile = releaseKeystore; storePassword = releasePassFile.readText().trim()
            keyAlias = "unreal227"; keyPassword = releasePassFile.readText().trim()
        }
    }
    // the glibc loader, libraries and engine modules ship as lib*.so files, extracted to the (executable) native library folder, never stripped
    packaging { jniLibs { useLegacyPackaging = true; keepDebugSymbols += setOf("**/*.so") } }
    buildTypes {
        debug { isMinifyEnabled = false; applicationIdSuffix = project.findProperty("ueDebugSuffix") as String? ?: ".test" }   // installs beside the player's app, with its own settings (-PueDebugSuffix=.x: beside another debug app too)
        release { isMinifyEnabled = false; signingConfig = signingConfigs.findByName("release") }
    }
    // src/unreal-res: the launcher icon, made from the player's install by tools/android_payload.py (game artwork: never committed)
    sourceSets["main"].res.srcDirs("src/main/res", "src/unreal-res")
}
