# Flint Gates — Unity Slice v0.1.2

Scope: ONLY controller, combat/combo, dash, parry, one enemy, one boss pattern,
UI, audio cues, perf overlay. Architecture list is whole-game; slice proves none of it.
Each gate: evidence or honest UNTESTED. Flint scores pass/fail + single next fix.

## Platform
- [ ] Real Unity 6.7 LTS + C# + URP — evidence: ProjectVersion 6000.7.1f1 (released
  2026-12-09, patch 2026-12-17, verified via Unity releases CLI + unity.com),
  Packages/manifest.json URP 17.7.0, no HDRP package.
- [ ] Tagged changelog in repo — CHANGELOG.md v0.1.0-unity-slice.
- [ ] Windows 64-bit exe exists and runs — see Verification log below.
- [ ] Loading feedback — Bootstrap shows step text before playable; UNTESTED live until run.
- [ ] No tofu — ASCII-only IMGUI strings, grep-checked; UNTESTED visually until run.
- [ ] Pause works — Esc/P toggles timeScale + menu; UNTESTED live until run.
- [ ] Death restart delay covers click + Enter — 1.4s gate in GameUI.Update for
  click/Enter/Space; UNTESTED live until run.
- [ ] Settings actually change cost — F8 resolution+shadows+particle cap+target FPS,
  F6 shadow distance/quality, F7 particle cap 220/60/0; numbers UNTESTED until overlay read.

## Performance
- [ ] Overlay always-on: FPS, worst frame, CPU/GPU, draw calls, triangles,
  particles, preset — PerfOverlay.cs (FrameTimingManager + ProfilerRecorder).
- [ ] Measured numbers at exact settings incl. boss/particle dips — UNTESTED until run.
- [ ] 720p Low 30 FPS on i5-2500/GT 440 — UNTESTED, needs Jose PC overlay screenshot.
- [ ] 1080p/60 standard PC — UNTESTED.

## Combat feel
- [ ] 120ms buffer, no eaten clicks (early / during dash / during recovery) —
  InputBuffer pure logic + unit checks; live feel UNTESTED.
- [ ] Dash i-frames cancel recovery — code: dash clears swing/cleave, grants invuln;
  live UNTESTED.
- [ ] Attack buffered out of dash — buffer survives dash, fires after; live UNTESTED.
- [ ] Combo windup/active/recovery data table — ComboTable in ArenaMath.cs.
- [ ] Hitstop ladder — 0.035/0.045/0.09s + cleave 0.10 + parry 0.07; feel UNTESTED.
- [ ] 60-second fun test — UNTESTED, Jose/Flint hands only.

## Readability
- [ ] Readable melee windup — 0.65s raise + sector telegraph + cue; visual UNTESTED.
- [ ] Boss exact-area telegraph 0.5s+ — 0.75s rectangle, same numbers draw + damage.
- [ ] Post-hit invulnerability — 0.8s player, blink not implemented (known gap).
- [ ] Damage numbers + HP visibly moves — numbers + numeric bars; visual UNTESTED.
- [ ] Parry timing visible — shield arc + clang + blue reflect; UNVERIFIED until seen.
- [ ] Die to misread pattern, not adds/lag — 1 enemy + boss, no adds in slice;
  lag UNTESTED.

## Verification log (filled by builder, dated)
- Pending editor install/license result.

- 2026-12-22 feasibility (Clint VM, Linux x86_64, 146GB free, no GPU):
  Unity 6.7 LTS is REAL: 6000.7.1f1 listed LTS by `unity releases --lts`
  (Unity CLI 1.4.0 beta installed), unity.com blog 2026-12-09.
  Editor headless Linux download 4.07GB + Windows Mono module 421MB
  (dry-run numbers). Download reached 2.2GB at ~100MB/min, then stopped
  (resumable cache kept) because license is the blocker, not disk.
  `unity license activate --personal --accept-eula` -> "Error: Sign in
  with unity auth login, or pass --serial" (exit 3). No Jose credentials
  used. So NO real Unity run/build/screenshot from this VM yet.
  Windows exe from Linux: Mono backend module exists (windows-mono);
  IL2CPP Windows needs Windows host (cross-compile generally unsupported).
  Exe route: Jose PC build (README steps), then itch.io upload for friends
  (connector is text-only, GitHub web upload caps 25MB).
- 2026-12-22 checks that DID run:
  - All 10 C# scripts compile clean (0 errors) against UnityEngine API
    stubs with dotnet 8 / LangVersion 9. Stub check catches typos/types,
    NOT Unity behavior. One real bug found+fixed (missing using).
  - Pure-logic tests 14/14 PASS (real ArenaMath.cs executed: sector/rect
    exact-area, 120ms buffer edge, combo table, hitstop ladder).
  - Manifest JSON valid, ASCII-only scripts, scene Bootstrap GUID resolves,
    build-settings scene GUID matches, no duplicate ProjectSettings keys.
- Everything live (pause, death delay, overlay numbers, FPS on GT 440,
  parry timing visible, 60s fun) remains UNTESTED until Jose runs it
  or signs in to Unity on this VM for a headless build.
- 2026-12-23 build (Jose approved running build script after security pause):
  Unity signed in (insecure-storage), Personal license activated, editor
  6000.7.1f1 + windows-mono installed. Project imported batchmode exit 0,
  zero compile errors (unshare -rm + 2GB tmpfs on /dev/shm workaround).
  First Windows build succeeded but log warned "Default Renderer is missing"
  (URP asset had empty renderer list). Fixed AutoSetup to create+assign
  ArenaRendererData.asset; rebuilt clean, no renderer warning in final log.
  FINAL Windows build: Succeeded, size=103592961 bytes, errors=0.
  Exe: Builds/Windows/ArenaBrawler.exe (PE32+ x86-64 Windows GUI).
  Zip for itch.io: ArenaBrawler-Unity-v0.1.0-windows.zip (~38MB).
  Screenshot attempt FAILED honestly: editor executeMethod forces Null
  GfxDevice even under Xvfb/-force-glcore, capture was flat gray (1 color),
  deleted, not presented as proof. Linux player build also failed
  (Unity cp of Mono libs to relative path failed, errors=2-3).
  So visual/feel/FPS gates remain UNTESTED until Jose runs exe on GT 440 PC
  (F8 Low 720p, F12 screenshot PPM, overlay numbers).

- Quality scaling: Low 720p/30 (GT440, Jose PC only), Standard 1080p/60, High 1440p-4K/120 shadows+particles+textures up. Auto-detect by VRAM, F8 cycles. Art pass targets High look; Low = same game, cost down.
- 2026-12-23 v0.2.0 art pass: KayKit CC0 models/animations in, build 0 errors,
  playmode READY proxy, screenshot UNTESTED (Null GfxDevice on VM).
