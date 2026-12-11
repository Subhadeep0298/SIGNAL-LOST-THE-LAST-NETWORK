# Mobile UI (0.3.0)

## Targets

| Item | Rule | Why |
|---|---|---|
| Aspect ratios | 16:9, 19.5:9, 20:9 landscape (plus 4:3 via `expand`) | Common Android phones |
| Touch targets | at least 64 UI px on the short edge (`UITheme.MIN_TOUCH`, `BUTTON_MIN_H`) | The UI is 720 px tall. On a 6.5" 20:9 phone that is about 10.6 px/mm, so 64 px is about 6 mm. The audit fails anything under 60 px. |
| Primary HUD controls | joystick 220 px, interact 230x96, RUN 110x80 | Thumb zones |
| Text | at least 14 UI px | Legible at arm's length |
| Safe area | interactive controls stay inside the display cutout safe area | Notches, punch-hole cameras, rounded corners |

## Pieces

- `scripts/ui/safe_area.gd` (`SafeArea`): converts `DisplayServer.get_display_safe_area()` (physical pixels) into UI pixels, with a 12 px minimum margin on every edge. `fit()` insets a full-rect Control, `fit_margins()` sets a MarginContainer to max(base, inset), and `track()` re-applies on every viewport resize (rotation, UI scale change). `SafeArea.override` forces insets for tests and desktop previews.
- Used by: HUD (whole HUD is inset), every `GamePanel` (frame margins), dialogue box, main menu.
- **Interface size** (Settings > Interface size: Standard 1.0, Large 1.15, Extra large 1.3): multiplies `content_scale_factor`, so buttons and text grow together. Saved as `[display] ui_scale`. At 1.3 a 16:9 phone has a 985x554 UI, the tightest layout we support.
- Responsive HUD (`HUD._layout`): the objective card fills the gap between vitals and shortcut buttons, and moves under the shortcuts when the gap is under 360 px.
- Panels that could overflow now adapt: main menu scrolls and shrinks its title on short screens; network legend and bench actions use flow containers; the bench info text scrolls in a capped box and side columns narrow; the workshop grid buttons shrink to 260 px.
- Scrolling: every long list is a `ScrollContainer` (drag to scroll on touch). The scrollbar is wider for thumbs.
- Multitouch buttons: see [controls.md](controls.md).

## Audit

`tests/ui_audit.gd` + `tests/ui_audit_runner.gd` open the main menu, HUD, all 13 panels and the dialogue box in 18 configurations (3 aspect ratios x no inset / 60 px left notch / 60 px right notch + 24 px bottom bar x UI scale 1.0 / 1.3). For every visible control they check:

- on screen, and interactive controls inside the safe area
- touch target size, slider height, text size
- not squeezed below its minimum size (wrapped labels, the circuit board)
- panel frame fits the safe area
- HUD widgets do not overlap

The test suite fails on any issue. For a readable report:

```
godot --headless --path . --script res://tests/ui_audit_report.gd
```

Before this work the audit found 675 issues; now 0. Screenshots at any phone shape:

```
SL_QUALITY=1 SL_SAFE_INSET=70,0,0,20 SL_UI_SCALE=1.3 xvfb-run -a -s "-screen 0 2400x1080x24" \
  godot --path . --rendering-driver opengl3 --resolution 2400x1080 --script res://tests/screenshots.gd
```

## Known limitations

- Safe-area insets were exercised with the override; the real `get_display_safe_area()` path has to be checked on a notched Android phone (Objective 7).
- The 4:3 tablet layout is not part of the audit yet.
- Interface size applies immediately to open panels; HUD fonts scale with it, but some custom-drawn widgets (map, spectrum, board) scale as images.
