# CITY DRIVE 3D

The `godot-car-game` branch contains the active CITY DRIVE 3D Android game in the `godot/` directory, built with Godot 4.4.1. The repository's original calculator application remains on `main`; game development must stay on this branch.

## Open the game

Open `godot/project.godot` in Godot 4.4.1. The project uses the Compatibility renderer for mobile devices and a 960×480 logical landscape layout.

## Android build

The GitHub Actions workflow is `.github/workflows/godot-android.yml`. It validates the project, exports the Android APK for ARMv7 and ARM64, runs the headless gameplay regression suite, verifies APK metadata and signatures, and uploads the artifact `city-drive-godot-android-apk` when all checks pass.

## Current scope

The project includes a procedural city, traffic and pedestrians, player vehicle and cockpit, touch controls, mission progression, tutorial notes, and pause/settings screens. The detailed scope and remaining validation items are tracked in `BRIEF.md`, `TODO.md`, and `NOTES.md`.

## Validation boundary

A successful headless test and APK export do not replace physical Android testing. Device launch, visual layout, touch interaction, frame rate and thermal behaviour still require verification on the target handset.
