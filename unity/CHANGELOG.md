# Changelog — Arena Brawler Unity

## v0.1.0-unity-slice — 2026-12-22

Foundation pivot: Godot/web scrapped as the going-forward base (kept in repo as history).
New Unity 6000.7.1f1 (6.7 LTS) + C# + URP 17.7.0 project, Windows PC first.

Added (60-second slice only):
- Runtime-bootstrap arena (one plane floor, walls, pillars, 1 directional light, ambient)
- Player: WASD/mouse, 3-hit combo data table, dash i-frames + dash-cancel,
  120ms input buffer all verbs, E parry/reflect, Q vacuum, RMB heavy cleave
- One melee enemy: 0.65s windup, exact sector telegraph, recover
- Boss pattern: Vesper Thorn spike line 0.75s exact rectangle telegraph + shard spread
- Post-hit invulnerability 0.8s, hitstop ladder, damage numbers, numeric HP bars
- Pause (Esc/P), death screen 1.4s click+Enter delay, loading feedback steps
- Perf overlay always-on (FPS/worst/CPU/GPU/draws/tris/particles/preset)
- Quality presets F8 Low 720p/30 / Standard 1080p/60, F6 shadows, F7 particle cap
- Procedural audio cues per verb, ASCII IMGUI (no tofu)
- Editor auto-setup: creates + assigns URP asset, Arena > Build Windows 64-bit Exe menu
- GATES.md checklist mapped to evidence or UNTESTED

Not included on purpose: floors, shop, blessings, hub, leaderboard, controller, sprite art.

## v0.1.0-unity-slice build — 2026-12-23
- Real Unity 6000.7.1f1 Windows Mono build succeeded (103,592,961 bytes, 0 errors)
- Fixed URP default renderer missing: AutoSetup creates/assigns ArenaRendererData
- QA screenshot hook: -arenaScreenshot <path.ppm> / F12 (PPM, camera render only)
- Screenshot proof on Clint VM failed (Null GfxDevice); GT 440 FPS still UNTESTED
