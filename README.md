# City Drive 3D (Unity 6)

A mobile-first 3D driving game replacing the former calculator prototype. The game is built with Unity 6 and Universal Render Pipeline (URP).

## Current implementation
- Runtime-generated 3D city loop, asphalt roads with procedural surface texture, lane markings, buildings, trees, parking bay and checkpoints.
- Four WheelColliders with suspension, speed-sensitive steering, rear-wheel motor torque, braking, reverse and handbrake.
- Landscape touch HUD, chase/hood/cockpit camera modes, centrifugal camera lean and top-down minimap.
- Free Drive, timed Parking and checkpoint Race modes.
- Two selectable procedural car body styles.
- RPM-linked synthesized engine sound and synthesized skid sound.
- Android IL2CPP / ARM64 / landscape build configuration.

Meshes and vehicle bodies are generated from real Unity 3D geometry. There are no 2D projected roads or fake-3D sprites and no third-party model licensing dependencies.

## Open and run
1. Install Unity **6000.0.32f1** with Android Build Support, Android SDK & NDK Tools, and OpenJDK.
2. Open the repository root in Unity Hub and wait for Package Manager.
3. In **Window > TextMeshPro > Import TMP Essential Resources**, import the TMP essentials when Unity prompts for them.
4. Select **City Drive > Generate Game Scene** if `Assets/Scenes/Main.unity` has not yet been generated.
5. Press Play. The runtime builds the city, car, HUD and driving controls.

## Build Android APK locally
1. Switch Build Settings to Android.
2. Ensure ARM64 (IL2CPP) is selected.
3. Build `Assets/Scenes/Main.unity` to an APK.

The Editor build helper is `BuildAndroid.Perform`.

## GitHub Actions
The `.github/workflows/unity-android.yml` workflow builds an ARM64 APK with GameCI. Add these GitHub Actions repository secrets:
- `UNITY_LICENSE`: Unity license file contents accepted by GameCI.
- `UNITY_EMAIL`: Unity account email.
- `UNITY_PASSWORD`: Unity account password for the build account.

Then open Actions → **Unity Android APK** → Run workflow. The workflow is manual-only so it will not repeatedly attempt builds before the Unity license is configured. The APK is uploaded as `city-drive-android-apk` for 30 days.

A successful workflow configuration is not proof of a successful APK build. Only download the artifact after the Unity build job completes successfully.

## Controls
- Left / Right: steer
- ACCEL: accelerate
- BRAKE / REV: brake; when nearly stationary it selects reverse
- HANDBRAKE: lock rear wheels for sliding
- CAM: chase → hood → cockpit
- MODE: Free Drive → Parking → Race
- CAR: switch between two 3D body styles
- AUTO: toggle automatic/manual transmission mode
- GEAR +: shift when in manual mode

## Performance
The city is intentionally generated from a modest number of primitive meshes and colliders, with a compact minimap. Profile on the intended Android phone before release. 30+ FPS is a target, not a verified guarantee until device profiling is completed.

## Current limitations
This is a playable prototype foundation, not a commercial-grade Dr. Driving clone. Vehicle tuning, polished licensed car assets, advanced traffic AI, real recorded audio, parking validation, and physical-device performance testing still require iteration.
