# Isometric Arena Brawler — ALPHA v0.1 playtest build

A fast isometric roguelite brawler in the browser. One file, no install,
no build step. All art and sound are generated in code.

## Play it

- **Offline:** double-click `index.html`. That's it.
- **GitHub Pages:** push this folder to a repo, then in the repo go to
  Settings → Pages → deploy from branch `main`, folder `/ (root)`.
  The game is served at `https://<your-username>.github.io/<repo-name>/`.

Best on desktop with mouse + keyboard. Touch controls appear on phones.

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Aim |
| Left-click | Attack combo (keep clicking — 4th hit is a finisher) |
| Right-click | Parry / heavy cleave |
| Space | Dash (i-frames — dash through danger) |
| Q | Lunge strike |
| E | Nova burst |
| R | Spinning ult (charged Tempest meter = bigger) |
| M / Tab | Map (pauses) |
| Esc / P | Pause + settings |

Keys can be remapped in pause settings. Screen shake, hit flash, damage
numbers, aim assist, and damage-taken assist are all adjustable there too.

### Parry, the core trick

- ◆ **Magic shots** (orb, flame, frost): parry them back — they turn blue,
  hit enemies, and heal you.
- ■ **Wooden arrows**: parrying just breaks them. No heal.
- Parry with nothing incoming = heavy cleave instead.

## Goal

Survive floor after floor. Clear rooms fast for wood & stone, spend them
on hub upgrades between runs, and pick elemental blessings (Mountain /
River / Fire / Tech) from portals as you descend.

- Smash crates and barrels for coins, hearts, and Tempest orbs.
- One **golden key** hides per floor — in a fighter, crate, or barrel.
  It unlocks that floor's small chest.
- **Every 5th floor:** boss fight, then a big chest — pick 1 of 3 upgrades.
- Lava burns (with a flashing breather to escape). Group enemies and
  slam them into it.
- Death shows a recap: what killed you, your stats, and one tip.
  Retry is one click.

## Leaderboard (local only)

Top 10 runs on **your device** — floor reached, time, kills, best combo,
date. Die on a qualifying run and you enter 3-letter initials, arcade
style. The board shows on the title and death screens.

No accounts, no server, nothing leaves your browser. To compare with
friends, hit **Copy score** on the death screen and paste the line into
chat:

> ⚔ ARENA BRAWLER — JOE reached Floor 7 in 4:32 · 58 kills · best combo x12 · 2026-12-22. Beat that!

## Known issues / not in yet

- **No in-run shop or rest stop yet** — planned next. Coins currently
  only feed hub upgrades.
- Hub upgrades last for the session only (settings and tutorial progress
  do save in your browser).
- Parry timing is still being tuned — tell us if it feels off.
- Balance past floor 10 is rough; enemy packs get spicy.
- Sound is synthesized live, so first click may pop on some browsers.

## Giving feedback (10 seconds)

Hit **Feedback** on the title screen, pause menu, or death recap.
Tap Fun / Meh / Boring, jot anything, hit **Copy feedback**, and paste
it into chat. It includes the version, floor reached, and your
device/browser automatically — no account, nothing is sent anywhere
until you paste it.

## Feedback we want

1. **First 60 seconds:** did you know what to do without reading this?
2. **Parry:** satisfying? Too strict / too easy? Did the ◆ vs ■
   difference read clearly?
3. **Feel:** do hits land with weight? Is the dash snappy?
4. **Difficulty:** what floor killed you, and did it feel fair?
5. **Readability:** could you always tell where you were, what's
   dangerous, and where to go next?
6. **Bugs:** anything stuck, invisible, unkillable, or soft-locked?
   A screenshot + what you were doing helps a ton.
7. **Fun check:** did you hit Retry without thinking? When did you
   get bored, if ever?

Thanks for testing!
