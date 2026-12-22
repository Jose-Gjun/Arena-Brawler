# Arena Brawler - Godot 4 port (ALPHA v0.8.1-godot - death overlay/input, EX tap, boss HP chunk)

Top-down action roguelite, PC-first. Web version stays live at
https://jose-gjun.github.io/Arena-Brawler/ — this folder is the Godot build.

## Open / run
1. Install Godot 4.8 (standard, not Mono): https://godotengine.org/download
2. Import this folder (`project.godot`) in Godot.
3. Press F5 / Play.

## Controls
- WASD move, mouse aim, left-click 4-hit combo
- E parry: directional shield arc (reflect magic blue, break wooden arrows)
- SPACE dash: ghost-trail burst, i-frames
- Q vacuum: hero roots, enemies spiral in and gather, rising suck sound
- RMB cleave: slow wind-up, wide heavy arc, big knockback, ground cracks
- R Tempest spin when meter is full, ESC pause, M mute, +/- volume
- SHIFT (hold or tap) + Click/E/Q/R/RMB = EX super move: FULL Tempest only, spends whole meter, 12s cooldown. Click game to focus keys on web; ESC/P pause
- F in pause/death copies feedback text
- Perf overlay always on (FPS + worst frame ms). Quality A/B: F6 glow, F7 lights, F8 particles (off/low/high). Web default: glow OFF, particles LOW
- Input buffer 120ms (clicks during dash/cooldown/Q are not eaten), dash cancels swing recovery / cleave wind-up
- Fair hits: 0.8s post-hit invulnerability (blink), boss test has no adds until Vesper phase 2, death input delay 1.4s (click/Enter/Space all guarded, test deaths never save score), ESC/P pause
- Title BOSS TEST buttons: VESPER (B, floor 10) / BRUTE (G, floor 5) — full HP + full Tempest + FIRE blessing, no score saved

## Export Windows .exe
1. In Godot: Editor → Manage Export Templates → Download and Install.
2. Project → Export → Windows Desktop → Export Project.
Preset is saved in `export_presets.cfg` (output `build/windows/ArenaBrawler.exe`).
A Web preset is included too (`build/web/index.html`).

## Smoke test
`godot --headless --path . -- --smoke` prints PASS/FAIL counts.

## Status
Done: core combat, dungeon rooms, lava, crates/chest/key, blessings,
rest-stop shop, Brute King (floor 5/15) + Vesper Thorn (floor 10/20, original bone-lance dancer: bone-spike eruptions, parryable bone shards, lance thrust, phase-2 scream ring), synthesized layered sound, death recap, local scores.
v0.4 visuals: isometric diamond dungeon, walls/pillars/torches, real 2D lights +
bloom, animated lava shader, GPU particles, articulated fighters, boss banner/HP bar.
Screenshot proof in `screenshots/` (title/boss-test/fight/ex/boss-or-shop/shop/q-vortex/dash-ghost/e-parry/rmb-cleave/thorn-intro/thorn-spikes/thorn-erupt/thorn-phase2). v0.8: perf overlay + bright telegraphs + no-adds boss test. v0.8.1: death recap on top layer over lava, boss HP ghost chunk + numbers, Shift tap EX window.
Regenerate: `godot --path . --resolution 1280x720 -- --shots=/abs/dir`
Not done yet: hub upgrades, Storm Warden, online leaderboard, controller,
more EX polish.
