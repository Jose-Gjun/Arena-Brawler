# Arena Brawler — Unity Slice v0.1.2

Fresh 60-second combat slice. Unity **6000.7.1f1 (Unity 6.7 LTS)**, C#, **URP 17.7.0**, no HDRP.
Windows PC first. This replaces the Godot foundation going forward; `godot/` and web v0.2 stay in the repo as history.

## What is in the slice (only this)

- One clean arena, WASD + mouse aim, 3-hit combo (windup/active/recovery data table)
- Space dash with i-frames + dash-cancel, 120ms input buffer on every verb
- E parry (directional shield arc, reflect shards back blue, heal on success)
- Q vacuum (rooted pull, rising sound) vs RMB heavy cleave (windup, wide arc) — distinct silhouettes
- One readable melee enemy (0.65s windup + exact sector telegraph)
- One boss pattern: Vesper Thorn spike line (0.75s exact rectangle telegraph) + parryable shard spread
- Damage numbers, HP bars with numbers, pause, death screen with 1.4s input delay
- Always-on perf overlay: FPS, worst frame, CPU/GPU ms, draw calls, triangles, particles, preset
- Quality presets that change real cost: F8 Low 720p/30 vs Standard 1080p/60, F6 shadows, F7 particle cap
- Procedural audio cues, zero audio assets. ASCII UI only, no tofu.

Not in slice: floors, shop, blessings, hub, leaderboard, controller. On purpose.

## Open on Jose's PC (exact steps)

1. Install **Unity Hub** from unity.com, sign in with your Unity account, activate free **Personal** license.
2. In Hub: Installs > Install Editor > **6000.7.1f1 (LTS)**. Modules: **Windows Build Support (Mono)**. (IL2CPP optional later; Mono builds faster for testing.)
3. Clone/pull this repo, in Hub: Add > select the `unity/` folder.
4. Open the project. First open downloads URP 17.7.0 packages — wait for the progress bar to finish.
   The project auto-creates `Assets/Settings/ArenaUrpAsset.asset` and assigns URP on first load
   (menu **Arena > Setup URP + Quality** re-runs it if needed).
5. Open `Assets/Scenes/ArenaSlice.unity`, press **Play**. Title/loading feedback shows, then the arena.
   You should see the perf overlay top-left and HP bars. If the screen is pink, URP was not assigned:
   run **Arena > Setup URP + Quality**, then Play again.
6. Build the exe: menu **Arena > Build Windows 64-bit Exe**.
   Output: `unity/Builds/Windows/ArenaBrawler.exe` (+ `ArenaBrawler_Data/` folder — keep them together).
7. Test on your PC: press **F8** for Low 720p, read overlay FPS/worst frame during boss spikes.
   Target: 30 FPS at 720p Low on i5-2500 / GT 440. Screenshot the overlay and send it back.

## Controls

WASD move · Mouse aim · Click combo · RMB cleave · E parry · Space dash · Q vacuum ·
Esc/P pause · F6 shadows · F7 particles · F8 preset

## Architecture (slice scope only)

- `Assets/Scripts/Core` — pure math + input buffer + combo table (no UnityEngine, testable),
  health/damage, hitstop, pooled particles, exact-area telegraphs, runtime bootstrap
- `Assets/Scripts/Player` — controller, buffered verbs, dash-cancel
- `Assets/Scripts/Enemy` — readable melee AI, parryable projectile
- `Assets/Scripts/Boss` — one pattern state machine
- `Assets/Scripts/UI` — IMGUI HUD/pause/death, perf overlay, quality presets
- `Assets/Scripts/Audio` — procedural cues
- `Assets/Editor` — URP auto-setup + Windows build menu

Scene is intentionally near-empty: `Bootstrap` builds arena/fighters/UI at runtime from
primitives, so there are no prefab/GUID chains to break. Art pass replaces primitives later.

## Performance rules for this project

Baked/ambient lighting where practical, one directional light, zero realtime point lights,
no volumetrics, pooled particles with hard caps, one floor draw call, simple URP Lit/Unlit
shaders, scalable presets. Min spec: i5-2500, 16GB, GT 440 ~1.5GB, DX11, Win10 64-bit.

See `GATES.md` for Flint's pass/fail checklist and honest UNTESTED items,
`CHANGELOG.md` for the tagged version history.

Quality: auto-detect default (Low 720p GT440-class / Standard 1080p / High 1440p-4K). F8 cycles presets, F6 shadows, F7 particles.
