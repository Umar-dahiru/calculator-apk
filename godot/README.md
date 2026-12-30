# City Drive 3D — Godot 4 Android project

This is the active mobile-first CITY DRIVE 3D project, built with Godot 4.4.1. The original calculator app remains unchanged on `main`.

## Current city and driving features

- Sensor-based landscape orientation for both landscape directions.
- Open-city district with a road grid, intersections, lane markings, zebra crossings, sidewalks and street lighting.
- Procedural low-poly buildings with repeated windows and façade variation.
- A dedicated market street with shop signs, storefront windows, awnings, market canopies, counters, produce crates and street furniture.
- Lightweight animated pedestrians and looping city traffic.
- CC0 Kenney Car Kit glTF vehicles for the player car, parked cars and city traffic, with separate paint, glass, lamp and wheel surfaces.
- A rigged CC0 Quaternius human mesh for pedestrians, with runtime clothing/skin materials and procedural walking bone poses.
- Smoother acceleration, coasting, braking, reverse, handbrake drift and speed-sensitive steering.
- Touch driving controls, chase/hood/cockpit views, mission-based parking progression, five-note tutorial, and tabbed pause/settings screens.
- Compatibility renderer, native 960×480 rendering, 2× MSAA default, anisotropic texture filtering and both Android ARMv7 and ARM64 ABIs.

## Android build

GitHub Actions workflow: `.github/workflows/godot-android.yml`

The workflow installs the Godot Android build template, validates the project, exports an APK, checks that both `armeabi-v7a` and `arm64-v8a` native libraries are present, and uploads the artifact `city-drive-godot-android-apk`.

## Scope and performance

This is an original mobile-friendly city-driving game inspired by broad open-world design ideas. It does not use GTA models, textures, maps, characters, branding or other proprietary assets. The environment is procedurally generated from lightweight geometry, not a photorealistic AAA asset pack. The target is a stable, readable 3D city on entry-level Android hardware; performance and visual quality still require testing on the target phone.

## Known validation boundary

A successful Android export proves that the APK was produced and contains the requested native architectures. It does not prove that every scene behaves correctly on a physical phone. Device launch, frame rate, touch input, orientation and thermal performance must be confirmed on the handset.
