# 🏎️ Racing Car Game — x86 Assembly (MASM + Irvine32)

A complete arcade racing game for the Windows console, written **entirely in 32-bit x86 assembly** (MASM, Irvine32 library).
You race against four computer-controlled cars over **3 laps in each of 2 levels**, collect coins and fuel, dodge obstacles, grab speed boosters and try to get on the **top-5 leaderboard**.

Built as the final project of **COAL (Computer Organization & Assembly Language)** at FAST NUCES, Islamabad.

![Assembly](https://img.shields.io/badge/language-x86%20assembly-blue)
![MASM](https://img.shields.io/badge/assembler-MASM-informational)
![Irvine32](https://img.shields.io/badge/library-Irvine32-green)
![Platform](https://img.shields.io/badge/platform-Windows%20console-lightgrey)

---

## 📸 Screenshots

| Intro | Start screen | Level 1 (grass) |
|:--:|:--:|:--:|
| ![Intro](docs/screenshots/intro.png) | ![Start](docs/screenshots/start.png) | ![Level 1](docs/screenshots/level1.png) |

| Level 2 (desert) | Result screen |
|:--:|:--:|
| ![Level 2](docs/screenshots/level2.png) | ![Result](docs/screenshots/result.png) |

▶️ **Demo video:** _add your link here_ (YouTube / Google Drive)

---

## ✨ Features

**Gameplay**
- 5 lanes, your car + 4 opponents, **3 laps per level**, random placement of everything in every lap
- **Level 1** – grass, wide track · **Level 2** – desert, narrow track, opponents **change lanes** (without driving through other cars)
- **Coins**, **obstacles**, **speed boosters** (opponents can take them too: first car wins), **fuel cans**
- **Fuel system** – the faster you drive the faster the tank empties; an empty tank leaves you crawling
- Collisions with the track edge, obstacles and other cars → points lost **and** a temporary slow-down
- **Three difficulties** (Easy / Normal / Hard) that change opponent speed, item counts, penalties and more
- Lap bonus, finish-position bonus, race timer, live **mini-map** of the track with a dot per car

**Screens and interface**
- Poster-style **intro**, **start screen** with the top-5 table, instructions, name entry, difficulty selection
- 3-2-1-GO countdown in big block letters, **pause screen**, animated **finish** (flags, confetti), **result screen**
- Textured grass / sand, scenery (oak and pine trees, bushes, cacti, rocks, boulders), red-white kerbs
- **Music and sound effects** (optional, `M` switches them on/off)

**Files**
- **Top-5 leaderboard** saved in `leaderboard.dat` (file handling with Irvine32)

---

## 🎮 Controls

| Key | Action |
|:--:|--|
| `A` / `D` | steer left / right |
| `W` / `S` | speed up / slow down |
| `P` | pause (then `P` or `1` resumes, `2` quits to the start screen) |
| `X` | leave the race |
| `M` | sound and music on / off |
| `1` `2` `3` | choose in the menus (Start / Instructions / Quit, Next Level / Race Again / Cancel) |

## 🏁 Rules and scoring (Normal difficulty)

| Event | Points |
|--|:--:|
| Coin | +10 (Hard: +15) |
| Completed lap | +50 |
| Finish position 1st / 2nd / 3rd / 4th / 5th | +200 / +150 / +100 / +50 / 0 |
| Touching the track edge | −5 and slow-down |
| Hitting an obstacle | −10 and slow-down |
| Hitting another car | −15 and slow-down |

Speed boosters make a car faster for about 3 seconds; a slow-down lasts about 2 seconds. Score never drops below 0 and carries over from Level 1 to Level 2.

| | Easy | Normal | Hard |
|--|:--:|:--:|:--:|
| Opponents | slower | standard | fast |
| Obstacles / coins / fuel cans | fewer / more / more | standard | more / fewer / fewer |
| Penalties (edge / obstacle / car) | 3 / 5 / 10 | 5 / 10 / 15 | 8 / 15 / 20 |
| Slow-down | 1.5 s | 2 s | 3 s |

---

## 🛠️ Build and run

**Requirements:** Windows, Visual Studio with the MASM + Irvine32 setup, **x86 (Win32)** configuration.

1. Create (or open) a Visual Studio **Irvine32 / MASM project** (x86).
2. Add `src/main.asm` to the project (or replace the project's `main.asm` with it).
3. Copy the sound files from `audio/` into the **folder the program runs from** (normally the project folder, next to where `leaderboard.dat` appears).
4. Build (`Ctrl+Shift+B`) and run (`Ctrl+F5`). The game uses a **120 × 30** console.

> The game also runs without the audio files – it is just silent. The score file is created on the first run.

---

## 📁 Project structure

```
racing-car-game/
├── src/
│   └── main.asm            the complete source code (≈ 5000 lines, 109 procedures)
├── audio/                  sound effects (WAV) – music files (MP3) go here too
├── docs/screenshots/       screenshots used in this README
├── .gitignore
└── README.md
```

---

## 🧠 How it works (technical notes)

- **Frame loop:** `RaceLoop` runs one frame about every 40 ms: `ReadKey` (never waits) → `UpdateWorld` → `Delay`. Nothing blocks, so all cars keep moving between key presses.
- **World coordinates:** every car has a *distance* (in 1/8 of a screen row). The player stays on screen row 25; everything else is drawn relative to it, so faster cars drift up the screen and slower ones fall behind. Laps, ranking and the mini-map are all computed from these distances.
- **No flicker:** the new picture is drawn first and only the *leftovers* of the old one are erased (`EraseOld...` procedures). Nothing is redrawn when nothing changed.
- **Table-driven design:** cars, items and scenery live in arrays. Levels and difficulties are just variables and small tables (`ApplyDifficulty` copies the chosen row into the variables the game uses), so the same code runs both levels.
- **Graphics with characters:** half-block characters (`▀ ▄ █`) double the vertical resolution. They are used for the car sprite, the big title letters, the barriers, the poster car and the **26 × 26 pixel mini-map**.
- **Ground texture:** the grass / sand pattern comes from a small hash of (column, world row), so it scrolls with the road and any single cell can be recreated when something is erased.
- **Collisions:** done in world coordinates (a car covers 2 rows × 3 columns), so even opponents that are off-screen collect boosters and hit obstacles.
- **File handling:** the leaderboard is one block of 5 records × 26 bytes (`4` score, `21` name, `1` difficulty) read and written with `OpenInputFile`, `ReadFromFile`, `CreateOutputFile`, `WriteToFile`.
- **Audio:** sound effects with `PlaySound`, looping music with MCI (`mciSendString`) – both from `winmm.lib`.

---

## 🔊 Audio credits

_Fill this in with the sources you used, for example:_

- Music: "…" by … — [Pixabay](https://pixabay.com/music/) (Pixabay Content License)
- Sound effects: simple tones generated for this project / [Kenney](https://kenney.nl/assets) (CC0)

---

## 👤 Author

**Shadab** — Roll no. 24i-3053 — FAST NUCES, Islamabad
COAL (Computer Organization & Assembly Language) — Final Project
