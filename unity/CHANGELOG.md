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

## v0.1.1 black-screen fix — 2026-12-23
- Jose PC (GT440, DX11 only): logo then black. Suspected DX12-first graphics API (D3D12 folder in v0.1.0 build) + no camera/UI until bootstrap end + near-black clear color.
- Force Direct3D11 only, windowed 1280x720 default, bright blue boot camera + on-screen boot log from first frame, boot-log.txt next to exe, audio failure ignored, camera starts at arena offset.

## v0.1.2 shader-strip crash fix — 2026-12-23
- Jose GT440 boot log: DX11/Low correct, crash at BuildArena ArgumentNullException shader.
- Root cause: URP shaders only referenced via Shader.Find, stripped from player build; editor playmode proxy could not catch it.
- Real Resources material assets (ArenaLit/ArenaUnlit/ArenaParticles), shaders added to Always Included, ShaderLib null-guards with boot-log fallback.
- Windows build succeeded 0 errors; materials verified in resources.assets; playmode proxy READY zero game exceptions. Exe not run on Windows (Linux VM).

## v0.2.0 art pass — 2026-12-23
- KayKit CC0 (Adventurers Knight, Skeletons Warrior/Mage, Dungeon props) via
  official KayKit-Game-Assets GitHub 1.0 repos; see CREDITS.md.
- Chunky rigged+animated fighters (76-95 clips), code movement, root motion off;
  Idle/Run/Attack/Attack2/Block/Dodge/Hit/Death via FighterAnim.
- Circular rim arena, gold trim, center emblem, 3 cover blocks, pillars/torches/
  banners outside ring, gold chest pickup, dark desaturated floor, fog void.
- Reserved hues: cyan player, red enemy rings/telegraphs, gold pickups, purple Vesper.
- Camera FOV 38, pitch ~52deg. Bloom+grade Volume on Standard/High, off on Low
  (fake halos). Gameplay/gates/BootGuard/DX11 unchanged.
- Build succeeded 0 errors size=116820886; models+materials verified in
  resources.assets; editor playmode READY, all models spawned, zero exceptions.
- Screenshot FAILED on VM (Null GfxDevice, flat gray) - visual proof = Jose run.
