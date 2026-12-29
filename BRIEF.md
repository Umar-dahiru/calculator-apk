# CITY DRIVE — Build Brief

This brief replaces the earlier City Drive game specification. Improve the existing Godot Android game; do not replace working features unnecessarily.

## Platform and layout
- Android landscape; logical layout 960×480.
- Target 30 FPS on a low-end Android phone.
- Use original designs and licensed or CC0 assets only. No paid assets, real vehicle brands, or real logos.

## A. Fix first
- Pause: hide all driving controls behind the settings screen.
- Speedometer: replace the upside-down road display with a small upright dial at top-centre.
- Remove “Explore the city” and the floating “D 1”.
- Put BRAKE/ACCEL labels fully inside their controls or remove them.
- Ensure indicators do not sit underneath the steering wheel.
- Keep the location name within screen bounds.

## B. Mission
- Player car starts parked in a marked bay, gear P, engine off.
- Press Start, hold brake, select D, follow route line and mini-map arrow, then park inside a green bay before the timer expires.
- Success requires the entire car inside the bay, stopped, and gear P.
- Score uses time remaining and parking accuracy, with crash penalties.
- Fail on timeout or heavy damage; provide Retry.
- Level 1: 3 minutes and a short route. Later levels: longer routes and tighter parking.

## C. Tutorial
Show exactly five notes, each once:
1. Start engine, hold brake, select D.
2. Steer with wheel; accelerate and brake.
3. Follow the route; use indicators at turns.
4. Obey traffic lights; avoid cars and people.
5. Park in the green bay and select P.

## D. Player car
Large SUV, approximately 4.9 × 2.0 × 1.9 m.

### Exterior
Glossy metallic reflective paint; curved panels and panel gaps; bumpers; grille; LED headlights; red tail lights; amber indicators; white reverse lights; tinted glass with visible seats and driver; wipers; side mirrors; door handles; roof rails; exhaust; number plate; spare wheel; round black treaded tyres; alloy rims; brake discs; wheel arches; ground shadow.

### Behaviour
Tyres spin; front wheels steer; suspension moves; body rolls; doors open at start; engine sound rises with speed; tyre squeal; crash scratches.

### Interior / camera
Leather seats; seat belts; dashboard; speed and RPM dials; fuel gauge; centre screen; air vents; AC knobs; gear console; handbrake; door panels; pillars; sun visors; rear-view mirror; driver's hands. Road must remain clearly visible.

## E. Controls
- Wheel: thick leather rim, stitching, three metal spokes, logo-free centre horn pad, smooth return to centre.
- Accelerator: tall brushed-metal pedal with rubber dots; tilts when pressed; harder press gives more speed.
- Brake: wide ridged pedal; sinks when pressed; brake lights illuminate.
- Gear: chrome slot and leather knob sliding P/R/N/D with click sound.
- Manual mode: + and - paddles.
- Handbrake: red P lever button.

## F. Traffic
Include five distinct sedans plus an SUV, pickup, and bus. Original invented designs/names; no real logos.

| Vehicle class | Dimensions (L × W × H, m) | Power | Design |
|---|---:|---:|---|
| Family sedan | 4.91 × 1.84 × 1.45 | 232 hp | Soft curves, wide low grille, white or silver |
| Luxury sedan | 4.76 × 1.82 × 1.44 | 255 hp | Smooth flowing body, long bonnet, black |
| Electric sedan | 4.72 × 1.85 × 1.44 | 271 hp | No grille, glass roof, flush handles, red, quiet |
| Premium sedan | 4.83 × 1.86 × 1.45 | 268 hp | Sharp lines, sloping rear, slim lights, grey |
| Sport sedan | 4.72 × 1.83 × 1.44 | 255 hp | Short overhangs, sporty bumper, blue |

All traffic vehicles should have distinct lights, rims and colours and comparable exterior detail to the player car. They keep lanes, stop at red lights, indicate, brake and avoid collisions.

## G. People
Realistic proportions, faces, hair, hands and shoes. Include men, women and children, varied skin tones and clothing, Nigerian native wear and hijab. People walk, wait, talk, sell goods and cross at zebra crossings.

## H. Buildings and roads
Shops, market stalls, houses, bank, school, mosque, church, filling station and car park. Add real-looking windows, doors, balconies, roofs, signboards and wall textures. Roads include asphalt, lane lines, kerbs, drains, traffic lights, signs, street lamps, trees, parked cars, sky and shadows.

## I. Settings
Pause screen with tabs, scrollable content and large buttons:
- Graphics: quality, shadows, traffic amount, view distance.
- Controls: wheel/buttons/tilt, sensitivity, control size.
- Driving: auto/manual, traffic-light help, route line.
- Sound: music, engine and horn sliders.
- Buttons: Resume, Restart, Replay tutorial, Quit.

## J. Performance and delivery
- Use licensed or CC0 3D models and textures.
- Use detail levels for distant objects.
- Target 30 FPS on a low-end phone.
- Work in this order: fixes, mission, tutorial, settings, player car, traffic, people, buildings, mirrors.
- After each item, record changes and test results in NOTES.md, then continue without waiting for a screenshot or routine approval.
- Continue until every item is finished.
- Work one item at a time: run the game, test, fix errors, tick the corresponding TODO checkbox, commit, then proceed.
- Do not ask for confirmation. Choose the simplest implementation and record choices in NOTES.md.
- If blocked by missing assets/API keys, record the blocker, use a placeholder and continue.
- Never tick an untested item.
- Do not delete working features or download paid assets.
- When all items are complete, build the APK and report working features, placeholders and failures.
