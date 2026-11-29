plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "de.kibot"
    compileSdk = 34

    defaultConfig {
        applicationId = "de.kibot"
        minSdk = 30          // Android 11: nötig für Bildschirmfotos über die Bedienungshilfe
        targetSdk = 34
        versionCode = 1
        versionName = "1.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
