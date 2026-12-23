# City Drive 3D — Godot Port

This is the Godot 4 port of the City Drive 3D mobile driving prototype. The original Unity project remains on the same branch as a reference and is not deleted.

## Current Godot implementation
- Procedurally generated 3D city blocks, roads, lane markings, trees, parking bay and race markers.
- Arcade 3D car controller with acceleration, braking, reverse, steering, handbrake, RPM and automatic/manual transmission state.
- Touchscreen driving controls plus keyboard controls for desktop testing.
- Chase camera and camera-view cycling controls.
- Free Drive, timed Parking and checkpoint Race modes.
- Basic loop traffic and selectable car paint/body presentation.
- Landscape Android orientation and ARM64 Android export preset.

## Build
The GitHub Actions workflow `.github/workflows/godot-android.yml` also installs the Android Gradle build template into `godot/android/build` before export. The workflow uses the current Android command-line tools action and downloads the official Godot editor and matching export templates, installs Android SDK tools, and exports a debug-installable APK. No Unity license is needed.

Run it from GitHub Actions → **Godot Android APK** → **Run workflow**. The artifact is named `city-drive-godot-android-apk`.

## Important status
This is an initial playable port, not a finished commercial-grade driving game. It still needs a successful CI export, runtime validation, real-device testing, and refinement of vehicle physics, camera views, minimap, audio and visual assets. APK availability must only be claimed after the workflow succeeds and the artifact is verified.
