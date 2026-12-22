# Calculator for Android

A lightweight native Android calculator built with Kotlin.

## Features
- Addition, subtraction, multiplication and division
- Decimal numbers and percentage
- Sign toggle, clear and delete
- Live result preview
- No internet permission or third-party runtime dependencies

## Build locally
Requires JDK 17, Android SDK platform 35, and Gradle 8.9.

```bash
gradle assembleDebug
```

The APK is generated at `app/build/outputs/apk/debug/app-debug.apk`.

## Download the APK
Every push to `main` runs the **Build Android APK** workflow. Open the repository's Actions tab, select the latest successful run, and download the `calculator-android-apk` artifact.
