# City Drive implementation notes

## Decisions
- Work only on branch `godot-car-game`; leave `main` untouched.
- Preserve the current procedural Godot scene and existing controls while fixing issues.
- Keep the 960×480 logical layout and Android landscape orientation.
- Use procedural geometry/materials and synthetic audio as temporary placeholders where licensed/CC0 assets are not already available.
- Prefer low-cost geometry and Compatibility renderer features for the low-end Android target.
- Keep TODO items unchecked until runtime behaviour has been tested. CI export success is not runtime or device testing.

## Known constraints / blockers
- No physical Android device is available to this build process for touch, frame-rate or visual acceptance testing. Device-only checks must remain unchecked until evidence is available.
- No third-party asset pack or API key is assumed. Missing high-detail character/vehicle assets will use procedural placeholders until a suitable CC0 source is verified.
- The current game is a procedural prototype; realistic reflective paint, detailed interiors, human faces and vehicle damage may require asset-backed work beyond primitive geometry.

## Build log
- Initial branch head inspected: `ca8cb17b1e3e2cbbd5b74bed2ff68c8bf3a317d6`.
- Existing Step 4 APK export passed CI previously; this does not establish the new brief's requirements.
