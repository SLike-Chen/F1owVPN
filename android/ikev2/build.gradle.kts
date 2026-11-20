plugins {
    id("com.android.library")
}

android {
    namespace = "com.orban.ikev2_vpn"
    compileSdk = 36

    defaultConfig {
        minSdk = 26
        consumerProguardFiles("proguard-rules.pro")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            // The Flutter-facing Kotlin bridge lives in :app so it can use the
            // Flutter embedding; this module only holds the strongSwan engine.
            java.srcDirs("src/main/java")
            jniLibs.srcDir("src/main/libs")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("androidx.annotation:annotation:1.9.1")
    implementation("androidx.core:core:1.13.1")
}
