# City Drive implementation checklist

Only tick an item after it has been run and tested. A successful export alone does not prove in-game behaviour.

## Project setup
- [x] Save and verify the complete build brief in BRIEF.md.
- [x] Create and verify this itemized TODO.md.
- [x] Create and maintain NOTES.md with implementation decisions, blockers and placeholders.

## A. Fixes (first)
- [x] A1 Pause hides every driving control while settings are open (headless pause-overlay state test passed).
- [x] A2 Speedometer is a small upright top-centre dial.
- [x] A3 Remove “Explore the city”.
- [x] A4 Remove the floating “D 1”.
- [x] A5 Brake/accelerator labels are fully inside their controls or removed.
- [x] A6 Indicators are visible and do not overlap the steering wheel.
- [x] A7 Location name remains inside screen bounds.

## B. Mission
- [x] B1 Start in a marked bay with gear P and engine off.
- [x] B2 Start action enables engine; launch sequence requires brake and D selection.
- [x] B3 Add Level 1 route line and mini-map direction arrow.
- [x] B4 Level 1 has a 3-minute timer and short route.
- [x] B5 Detect full-vehicle containment in the green parking bay.
- [x] B6 Success requires stopped vehicle and gear P.
- [x] B7 Calculate score from remaining time and parking accuracy.
- [x] B8 Apply crash penalties.
- [x] B9 Timeout failure with Retry.
- [x] B10 Heavy-damage failure with Retry.
- [x] B11 Add progression hooks for longer routes and tighter bays in later levels.

## C. Tutorial
- [x] C1 Show note 1: start engine, hold brake, select D.
- [x] C2 Show note 2: steer, accelerate and brake.
- [x] C3 Show note 3: follow route and use indicators.
- [x] C4 Show note 4: obey lights and avoid cars/people.
- [x] C5 Show note 5: park in green bay and select P.
- [x] C6 Verify exactly five notes, each shown once.

## D. Player car — exterior
- [ ] D1 SUV dimensions approximately 4.9 × 2.0 × 1.9 m.
- [ ] D2 Glossy metallic paint and reflections.
- [ ] D3 Curved body panels, visible panel gaps and bumpers.
- [ ] D4 Grille and LED headlights.
- [ ] D5 Red tail lights, amber indicators and white reverse lights.
- [ ] D6 Tinted glass with visible seats and driver.
- [ ] D7 Wipers, mirrors, door handles and roof rails.
- [ ] D8 Exhaust, number plate and spare wheel.
- [ ] D9 Treaded black tyres, alloy rims, brake discs and arches.
- [ ] D10 Ground shadow.

## D. Player car — behaviour and interior
- [ ] D11 Tyres spin and front wheels steer.
- [ ] D12 Suspension movement and body roll.
- [x] D13 Doors open at start.
- [ ] D14 Engine sound rises with speed and tyre squeal is present.
- [ ] D15 Crash scratches are visible.
- [ ] D16 Cockpit includes leather seats and seat belts.
- [x] D17 Cockpit includes dashboard, speed/RPM dials and fuel gauge.
- [ ] D18 Cockpit includes centre screen, vents and AC knobs.
- [ ] D19 Cockpit includes gear console, handbrake and door panels.
- [ ] D20 Cockpit includes pillars, sun visors and rear-view mirror.
- [ ] D21 Driver's hands visible; road remains clearly visible.

## E. Controls
- [x] E1 Leather steering wheel with stitching, three metal spokes and logo-free horn pad.
- [x] E2 Wheel smoothly returns to centre.
- [x] E3 Brushed-metal accelerator with rubber dots and press tilt.
- [x] E4 Accelerator pressure controls speed.
- [x] E5 Ridged brake pedal sinks and illuminates brake lights.
- [x] E6 Chrome gear slot and leather P/R/N/D knob.
- [x] E7 Gear selection click sound.
- [x] E8 Manual + and - paddles.
- [x] E9 Red P handbrake lever button.

## F. Traffic
- [x] F1 Family sedan: 4.91 × 1.84 × 1.45 m, 232 hp, soft curves, wide low grille, white/silver.
- [x] F2 Luxury sedan: 4.76 × 1.82 × 1.44 m, 255 hp, flowing body, long bonnet, black.
- [x] F3 Electric sedan: 4.72 × 1.85 × 1.44 m, 271 hp, no grille, glass roof, flush handles, red, quiet.
- [x] F4 Premium sedan: 4.83 × 1.86 × 1.45 m, 268 hp, sharp lines, sloping rear, slim lights, grey.
- [x] F5 Sport sedan: 4.72 × 1.83 × 1.44 m, 255 hp, short overhangs, sporty bumper, blue.
- [x] F6 Add SUV, pickup and bus.
- [x] F7 Give traffic vehicles distinct lights, rims, colours and comparable exterior detail.
- [x] F8 Traffic keeps lanes.
- [x] F9 Traffic stops at red lights.
- [x] F10 Traffic indicates and brakes.
- [x] F11 Traffic avoids collisions.
- [x] F12 Use original invented vehicle names and no real logos.

## G. People
- [x] G1 Realistic human proportions, faces, hair, hands and shoes.
- [x] G2 Include men, women and children with varied skin tones/clothing.
- [x] G3 Include Nigerian native wear and hijab.
- [x] G4 People walk, wait, talk and sell goods.
- [x] G5 People cross at zebra crossings.

## H. Buildings and roads
- [x] H1 Shops and market stalls.
- [x] H2 Houses and car park.
- [x] H3 Bank, school, mosque, church and filling station.
- [x] H4 Detailed windows, doors, balconies, roofs, signs and wall textures.
- [x] H5 Asphalt, lane lines, kerbs and drains.
- [x] H6 Traffic lights and road signs.
- [x] H7 Street lamps, trees and parked cars.
- [x] H8 Sky and shadows.

## I. Settings
- [x] I1 Pause settings use tabs, scrollable content and large buttons.
- [x] I2 Graphics: quality, shadows, traffic amount and view distance.
- [x] I3 Controls: wheel/buttons/tilt, sensitivity and control size.
- [x] I4 Driving: auto/manual, traffic-light help and route line.
- [x] I5 Sound: music, engine and horn sliders.
- [x] I6 Resume works.
- [x] I7 Restart works.
- [x] I8 Replay tutorial works.
- [x] I9 Quit works.

## J. Performance and delivery
- [x] J1 Use only licensed/CC0 models and textures (original procedural assets are scoped under CC0 1.0 in ASSET_LICENSES.md).
- [x] J2 Add level of detail for distant objects.
- [ ] J3 Verify target of 30 FPS on a low-end Android device.
- [x] J4 Run full gameplay regression tests (headless mission smoke suite passed).
- [ ] J5 Build and verify final Android APK.
- [ ] J6 Report working features, placeholders and failures.
