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


## 2026-12-29 autonomous build pass
- A1 pause overlay z-order and held-input reset committed as `adf88329a4ed23f56b685bb062f955fb0e0dda8d`; Android CI run 68 passed. This is a compile/export and headless smoke result, not physical-device UI verification.
- A2-A7 implementation committed across `1abc973dea26f7d5aa223a110c6510330a1497b2`, `89e789d542416423dc2f2fc0ad0df2079ed589b3`, and `2f00f05dd18bba9c211d8c225be14f60cee881af`: speedometer arc changed to the upper semicircle and reduced to 132×78 at top-centre; obsolete free-drive prompt removed; floating gear text hidden; pedal labels removed; indicators moved clear of the steering-wheel bounds; location label moved to the upper-left safe area.
- CI runs 69, 70 and 71 were still running at the time of this note. Do not mark A1-A7 tested until the latest run passes and an actual game view is available; visual layout remains unverified on a device.
- The current project still has a legacy 100-tip onboarding manifest and free-drive auto-start flow. These conflict with the new five-note tutorial and mission start requirements and must be replaced in the upcoming mission/tutorial work.


## Mission and tutorial implementation in progress
- Replaced the legacy 100-entry onboarding data with exactly five requested mission notes. Each note has a unique trigger and is persisted as seen once per install; note triggers are wired to first launch, acceleration/braking, indicators, traffic movement and approach to the parking bay.
- Added explicit engine-off startup and a Start button. The car remains in P; selecting D is blocked until the engine is started and the brake is held.
- Added a marked start bay, a Level 1 blue route line, a 180-second timer, minimap route/next-waypoint arrow, four-corner parking-bay containment, stopped-and-P success condition, retry overlay, impact damage tracking, heavy-damage failure, crash penalties and a time-plus-parking-accuracy score.
- Automated builds 73–80 exposed stale CI assertions from the previous free-drive/100-tip design; their Godot parse/export stage passed where reached, but the later hard-gate failed against obsolete assertions. CI assertions have now been updated to the new mission/tutor/HUD requirements. Runs 81–85 are being used to verify the updated gates and longer headless startup.
- No physical Android run or rendered screenshot has been performed. Mission playability, touch interactions, visual alignment and real-device performance remain unverified; corresponding TODO items stay unchecked.


## Additional implementation pass (2026-12-29)
- Pause settings now use Graphics, Controls, Driving and Sound tabs in a scrollable panel, with sensitivity/control-size sliders and Resume, Restart, Replay Tutorial and Quit actions. Control-size maximum is capped so the pedals and wheel remain within the 960×480 viewport.
- Added a generated engine loop whose pitch and volume rise with RPM/speed, a tyre-squeal loop driven by tyre slip, brake-linked rear lamp intensity, and simple suspension/body pitch response. The Music bus currently has no music track; the Music slider is therefore a placeholder. The traffic-light-help option is also a stored UI option pending a player-facing assistance implementation.
- The SUV now has metallic body volumes, tinted windows, cabin seats/dashboard/driver, opening doors, mirrors, roof rails, handles, wipers, grille, lamps, bumpers, plate, exhaust, rear spare wheel, treaded tyres, discs, alloy spokes, wheel arches and a ground shadow. Several parts are procedural primitives, not imported licensed assets.
- Traffic now has eight invented vehicle names/classes (five sedans, SUV, pickup, bus), class-specific scale/trim, lane placement, corrected headings, signal phases, corner indicators and proximity-based spacing/people avoidance. Medium traffic settings show four at once; all eight variants are in the scene.
- Pedestrians now have varied skin tones and outfits, including native-style clothing, hijab and child proportions; walk, wait, talk, sell and zebra-cross behaviours are represented. They remain procedural low-poly characters, not photorealistic models.
- Added procedural bank, school, mosque, church, filling station, residences and car-park landmarks, plus drain grates, road signs and parked cars. Existing procedural roads, lane markings, curbs, lamps, trees and sky remain.
- Added three low-resolution live SubViewport mirrors with individual hide/show toggles. Mirror rendering and all visual composition still require physical-device inspection.
- The headless Android build/export and static regression gates have passed through the civic-landmark/pedestrian changes (run 115). Newer traffic/road/audio/mirror commits are still building in runs 116–122. Do not mark visual or device-dependent TODO items complete until a real Android run is verified.


## Mission progression, controls and visual pass
- Added Level 2 and Level 3 progression. Routes extend around the outer city loop and parking bays narrow from 6.5 m to 5.5 m and 4.8 m; time limits increase to 4 and 5 minutes. Success offers Next Level; failure offers Retry.
- Parking validation now checks all four corners against the approximate 4.9 m × 2.0 m SUV footprint rather than a smaller rectangle.
- Accelerator pressure is analog (uses Android touch pressure when available and touch position as a fallback); the physics controller now applies proportional throttle. The brake pedal sinks under pressure and rear lamp intensity follows braking.
- Added stitched leather-style steering rim, leather-look gear knob, generated gear-click sound, manual +/− shift buttons and red P handbrake styling.
- Added cockpit speed, RPM and fuel dials with moving needles. Fuel decreases gradually while the engine is running.
- Added three low-resolution SubViewport rear-view mirrors with individual hide/show toggles. Moved the speedometer, location and timer labels to avoid overlapping the mirror layout.
- Added simple distant vehicle proxies and detail visibility ranges for non-player vehicles and secondary scene geometry. Default frame cap is 30 FPS; actual sustained frame rate remains unmeasured on the target phone.
- Vendor pedestrians now have a small goods stall. Pedestrians stop near the player; traffic slows for pedestrians and nearby vehicles, stops at red signal phases and blinks indicators at circuit corners.
- Remaining known placeholders: the generated procedural people/vehicles/buildings are low-poly original geometry rather than photorealistic CC0 downloads; traffic dimensions scale each vehicle and horsepower influences its cruise-speed range, but traffic does not yet use a full individual engine/torque model. The Music slider now controls an original generated synth-pad loop. Player-facing traffic light guidance is active when enabled.
- No visual/device checklist item has been ticked. Headless Godot startup/export is not equivalent to testing the controls, mirrors, lighting, collisions or performance on Android.

- The project uses Godot's Compatibility renderer for mobile. SSR/SSAO are not supported there, so the quality setting now uses supported MSAA, FXAA, 3D render scale, reflection-probe density and shadow controls instead of requesting unsupported SSR/SSAO.

- Default startup now uses Low graphics, shadows off, Low traffic (two active traffic vehicles) and Low view distance for the 30 FPS low-end target. Medium shows four vehicles and High shows all eight; the eight vehicle classes remain available in the scene. The quality controls can be raised in pause settings.

- The headless gameplay smoke suite passed in workflow run 188, covering automatic loading, parked/P/engine-off startup, engine start, brake-to-D interlock, route/minimap data, pause overlay, manual paddle visibility, Level 1 parking success and score, Level 2 progression, retry, timeout failure and heavy-damage failure. That run's separate static gate failed on an outdated indicator-position assertion; the indicator layout was then moved below camera/horn, and a fresh workflow run is required to validate the updated gate.

- Workflow run 191 passed Android export, gameplay smoke tests, static feature checks, APK architecture/package verification and artifact upload. Its APK artifact is an interim build from commit 88e4366; later HUD/traffic/test changes are being built separately, so it is not the final deliverable.

- Workflow run 197 passed the expanded settings/gameplay smoke suite: graphics quality and shadows, traffic density, view distance, wheel/buttons/tilt, steering sensitivity and control size, route-line toggle, red-light help, and music/engine/horn volume controls. It also passed static checks and produced an installable APK; later tutorial/audio/Level 3 assertions are being verified in subsequent runs.

- Disabled SSR/SSAO at environment creation as well as in quality changes; both are unsupported by the mobile Compatibility renderer. Mobile quality tiers use MSAA/FXAA, 3D render scale, shadows and reflection-probe density.

- Explicit WAV loop boundaries are now set for the generated music, engine and horn streams; the gear selector click is a one-shot sound. The headless suite caught a music-loop playback issue and now checks music playback after the loading screen.

- Added a procedural masonry facade material to civic and market buildings, plus roof geometry and named doors/windows/balconies/signboards. The original procedural geometry, shader and generated audio are scoped under CC0 1.0 in ASSET_LICENSES.md; no third-party or paid packs were downloaded.
- Expanded validation covers vehicle classes/specifications and styling, traffic-light behaviour and collision avoidance, pedestrian styles/behaviours, road furniture, building components, mirrors, controls and HUD bounds. Remaining visual/device-only checks are kept unchecked until they can be verified.
- Player vehicle lighting now switches white reverse lamps with R and plays a short click when indicators are toggled.
- Physical 30 FPS validation on a low-end Android handset cannot be performed by GitHub Actions; the game caps at 30 FPS, defaults to Low graphics, and uses LOD, but this is not a measured device result. TODO J3 remains unchecked until a real handset run is available.
