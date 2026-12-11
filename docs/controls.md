# Camera and controls (0.3.0)

## Player-facing controls

| Action | Touch | Desktop |
|---|---|---|
| Move (relative to the camera) | left virtual joystick | WASD / arrows |
| Look around (orbit) | swipe on empty screen with one finger | right or middle mouse drag, Q / R |
| Zoom | pinch with two fingers | mouse wheel, + / - , PageUp / PageDown |
| Recentre camera | Settings > Reset camera view | Home |
| Run | RUN button (toggle) | Shift |
| Interact | context button bottom right | E / Space |

All of these work together: one thumb on the joystick, the other swiping the camera or tapping RUN / interact.

## Settings (Settings > Camera)

Stored in `user://settings.cfg` under `[camera]`. A settings file from 0.1/0.2 has no `[camera]` section and loads with defaults.

| Setting | Range | Default | Effect |
|---|---|---|---|
| Camera sensitivity | 0.25 to 3.0 | 1.0 | Multiplies swipe, mouse and Q/R turn speed |
| Camera smoothing | 0 to 1 | 0.5 | 0 snappy, 1 very smooth (follow and rotation) |
| Invert horizontal / vertical swipe | on/off | off | Flips the swipe direction |
| Pinch to zoom | on/off | on | Two-finger zoom |
| Camera avoids walls | on/off | on | Shape-cast collision |

## How it works

- `scripts/world/follow_camera.gd`: orbit camera. State is `yaw_goal`, `pitch_goal`, `zoom_goal` (written by input) and the smoothed `yaw`, `pitch`, `zoom`. Yaw 0 with zoom 1 is exactly the old fixed 3/4 offset (`offset_inside` / `offset_outside`), so the default view did not change. Pitch is clamped to 18° to 72°, zoom to 0.55x to 1.45x.
- `scripts/world/camera_math.gd` (`CameraMath`): pure static helpers for orbit offsets, swipe-to-angle, camera-relative movement, frame-rate independent smoothing (`1 - exp(-k·dt)`) and the collision clamp. No scene access, so every function is unit tested.
- `scripts/world/touch_gestures.gd` (`TouchGestures`): tracks only the touches the camera owns. One finger orbits, two fingers pinch. Lifting one finger of a pinch resumes orbiting without a jump.
- `scripts/ui/multi_touch.gd` (`MultiTouch`): Godot only turns finger 0 into a mouse click and `Button` only reacts to mouse clicks, so a second finger could not press RUN or interact while the first held the joystick. HUD buttons now also react to `InputEventScreenTouch` from other fingers.
- `Player.camera_yaw()` reads the active camera's yaw and `CameraMath.camera_relative` rotates the stick/keyboard vector by it.

### Why touches never fight the UI

The camera reads touches in `_unhandled_input`. A touch that starts on a Control with `mouse_filter` STOP (buttons, joystick, panels, the objective card) is consumed by the GUI first and never reaches the camera. A drag is only applied if the camera saw that finger's press. Gestures are cleared while a panel or dialogue is open. Mouse events emulated from touch (`device == -1`) are ignored by the camera and the joystick, so one finger never produces two inputs.

### Collision

Each frame the camera sphere-casts (radius 0.25 m) from a pivot 1.2 m above the player's feet to the wanted camera spot, excluding the player's own body, and stops at the first static collider. Moving in is instant (no clipping through walls), moving back out is smoothed. The minimum distance is 1.6 m. One shape cast per frame; it uses the existing wall and prop collision, no new colliders.

## Tests

`tests/test_runner.gd` section "Camera and touch controls" (39 checks): maths, gestures, real touch events pushed through the viewport (joystick + RUN + camera swipe at the same time, taps on HUD buttons, pinch, panel blocking), desktop mouse, camera-relative walking, wall collision in the workshop, smoothing, and settings persistence including an old settings file.

`tests/screenshot_runner.gd` adds `22_camera_orbit_street` and `23_camera_collision_workshop`.

## Known limitations

- When a wall pushes the camera very close, the character fills much of the screen. A later step could fade the character or nearby walls.
- Touch behaviour was tested with synthetic touch events in the headless engine, not yet on a physical Android device (Objective 7).
