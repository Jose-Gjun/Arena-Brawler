# Arena Brawler — Godot 4 port (ALPHA v0.3-godot)

Top-down action roguelite, PC-first. Web version stays live at
https://jose-gjun.github.io/Arena-Brawler/ — this folder is the Godot build.

## Open / run
1. Install Godot 4.8 (standard, not Mono): https://godotengine.org/download
2. Import this folder (`project.godot`) in Godot.
3. Press F5 / Play.

## Controls
- WASD move, mouse aim, left-click 4-hit combo
- E parry (reflect magic, break wooden arrows), SPACE dash (i-frames)
- Q pull, R Tempest spin when meter is full, ESC pause, M mute, +/- volume
- SHIFT + Click/E/Q/R = EX super move: FULL Tempest only, spends whole meter, 12s cooldown
- F in pause/death copies feedback text

## Export Windows .exe
1. In Godot: Editor → Manage Export Templates → Download and Install.
2. Project → Export → Windows Desktop → Export Project.
Preset is saved in `export_presets.cfg` (output `build/windows/ArenaBrawler.exe`).
A Web preset is included too (`build/web/index.html`).

## Smoke test
`godot --headless --path . -- --smoke` prints PASS/FAIL counts.

## Status
Done: core combat, dungeon rooms, lava, crates/chest/key, blessings,
rest-stop shop, Brute boss, synthesized layered sound, death recap, local scores.
Not done yet: hub upgrades, Storm Warden, online leaderboard, controller,
more EX polish.
