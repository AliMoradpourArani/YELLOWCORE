<div align="center">

<img src="docs/assets/hero.png" alt="YELLOWCORE — هستهٔ زرد" width="760" />

# ⚡ YELLOWCORE (`هستهٔ زرد`)

### An arcade reactor-defense strategy game — hold the perimeter against escalating geometric swarms, balance Charge vs. Wave Interest, and forge an unstoppable core.

[![Play Live in Browser](https://img.shields.io/badge/▶_Play_Live-In_Browser-ffd24a?style=for-the-badge&logo=googlechrome&logoColor=070b12)](https://yellowcore.aaammmmoradali-4oqgv.arvanedge.ir/)
[![Showcase Page](https://img.shields.io/badge/Game_Showcase-GitHub_Pages-46d9d2?style=for-the-badge&logo=githubpages&logoColor=070b12)](https://alimoradpourarani.github.io/YELLOWCORE/)
[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)

**GDScript · Procedural Vector Graphics & Audio · Single-File HTML5 Edge Edition · Desktop & Mobile · Online Leaderboard**

<br />

![YELLOWCORE Live Gameplay](docs/assets/gameplay.gif)

</div>

---

## 🎯 About the game

**YELLOWCORE (`هستهٔ زرد`)** is a high-contrast tactical tower-defense arcade game inspired by *The Tower*, built with **Godot 4.7** and paired with a 1:1 **single-file HTML5 Edge Edition** deployed on ArvanCloud Edge so anyone can jump in and play immediately from desktop or mobile.

You command a lone hexagonal uranium reactor in the center of a dark arena. Every wave sends sharper, faster, and deadlier geometric enemies converging on your core. Your turret targets and fires automatically — **your real weapon is tactical decision-making**:

> **Spend Charge now to survive the current wave, or hold it for +10% Wave Interest? Empower Offense, fortify Defense, or unleash a timed EMP shockwave?**

Clear **4 escalating 10-wave stages** — each ending in a multi-phase Wave-10 Boss and a **Boss Card Draft** — unlock **2× battle speed**, and push your build to the limit in **Endless Mode** while competing on the live online leaderboard.

<div align="center">

### 👉 [**Click here to play YELLOWCORE live in your browser**](https://yellowcore.aaammmmoradali-4oqgv.arvanedge.ir/) · [**Dedicated Showcase Page**](https://alimoradpourarani.github.io/YELLOWCORE/)

</div>

<br />

## 📸 Screenshots

<table align="center">
  <tr>
    <td align="center" width="50%"><b>Active Endless Combat</b></td>
    <td align="center" width="50%"><b>Wave 10 Boss Encounter</b></td>
  </tr>
  <tr>
    <td><img src="docs/assets/combat.png" alt="Active Endless Combat" /></td>
    <td><img src="docs/assets/boss.png" alt="Wave 10 Boss Fight" /></td>
  </tr>
  <tr>
    <td align="center"><b>Boss Card Reward Draft</b></td>
    <td align="center"><b>Core Workshop (Permanent Upgrades)</b></td>
  </tr>
  <tr>
    <td><img src="docs/assets/cards.png" alt="Boss Card Draft" /></td>
    <td><img src="docs/assets/workshop.png" alt="Core Workshop" /></td>
  </tr>
  <tr>
    <td align="center"><b>Opening Delivery Cutscene</b></td>
    <td align="center"><b>Online Leaderboard &amp; Invites</b></td>
  </tr>
  <tr>
    <td><img src="docs/assets/cutscene.png" alt="Opening Cutscene" /></td>
    <td><img src="docs/assets/leaderboard.png" alt="Online Leaderboard" /></td>
  </tr>
  <tr>
    <td align="center"><b>Minimalist Main Menu</b></td>
    <td align="center"><b>Responsive Mobile Portrait (390×844)</b></td>
  </tr>
  <tr>
    <td><img src="docs/assets/menu.png" alt="Main Menu" /></td>
    <td align="center"><img src="docs/assets/mobile.png" alt="Mobile Portrait Gameplay" width="240" /></td>
  </tr>
</table>

<br />

## ✨ Key features

- **Dual-Currency Economy**:
  - ⚡ **Charge (In-Run Cash)** — earned per kill and per wave; spent inside the live **Battle Workshop** across Attack, Defense, and Utility tabs, or banked for **10% Wave Interest** between waves.
  - 🪙 **Golden Credits / Scrap (Meta-Currency)** — persists across runs for permanent **Core Workshop** upgrades up to **Lv. 14** plus **2× Battle Speed**.
- **Progressive Disclosure HUD**: Starts clean with core offensive stats (`Damage`, `Fire Rate`, `Range`, `Crit`) and dynamically unlocks **Defense** (`HP`, `Armor`, `Thorns`, `Regen`) and **Utility** (`Charge Multiplier`, `Free Wave Upgrade`) as you advance.
- **Tactical EMP Shockwave**: Unlocks after Stage 1 — arm the EMP button and click anywhere inside the arena to detonate a **4.5× damage** pulse across a **22% arena radius** (`20s` cooldown).
- **7 Boss Reward Cards** *(max Lv. 3 per run; Stage 1 boss grants 1 pick, Stages 2–4 grant 2 picks)*:
  - **Barrel** (`+22%` damage/lvl) · **Lens** (`+6%` range/lvl) · **Capacitor** (`+14%` fire rate/lvl)
  - **Nova Pulse** (10–14 radial bolts every `3.1s–5.4s`)
  - **Dual Barrel** (simultaneous front + rear shots at `55%–95%` damage)
  - **Ricochet** (`35%–75%` projectile bounce chance at `65%` damage)
  - **Core Leech** (restores `1.4%–3.6%` max HP on every kill)
- **4 Campaign Stages + Endless Mode**: Conquer *Squares*, *Circles*, *Triangles*, and *Pentagons*, then unlock **Endless Mode (`حالت بی‌نهایت`)** with continuous wave scaling.
- **Live Online Leaderboard & Mutual Referral System**: Powered by ArvanCloud Edge + Baserow REST API — submit high scores securely with client tokens and share `?ref=YC-...` invite links for **+50 mutual credits**.
- **100% Procedural Art & Audio**: Every sprite, geometric enemy, explosion burst, damage number, UI icon (`GeometryIcon`), and synth sound effect (`Snd`) is generated cleanly in code — zero external sprite sheets.

<br />

## 🔺 Enemy & boss roster

| Unit | Shape | Tactical Behavior |
| --- | --- | --- |
| **Red Soldier** (`سرباز سرخ`) | 🟥 Square | Relentless baseline swarmer that tests fire rate |
| **Fast Soldier** (`سرباز تند`) | 🟨 Square | High-speed sprinter (`2.1×` speed) closing distance fast |
| **Heavy Soldier** (`سرباز سنگین`) | 🟦 Square | High-mass armored tank (`5×` HP, knockback resistant) |
| **Circle** (`دایره`) | 🟣 Circle | Orbits/flanks the core and performs lateral dashes to evade shots |
| **Triangle** (`مثلث`) | 🟧 Triangle | Stops at mid-range (`45%–85%`) and fires ranged energy bolts |
| **Pentagon** (`پنج‌ضلعی`) | 🔷 Pentagon | Protected by an energy shield (`16` base shield HP) before hull damage |
| **Stage Bosses (Wave 10)** | 👑 Giant Shapes | *Giant Square* → *Giant Circle* → *Giant Triangle* (3-shot volley) → *Final Pentagon* (`720` HP + `90` Shield) |

<br />

## 🕹️ Controls

| Action | Input |
| --- | --- |
| **Buy In-Run Upgrades** | Click / tap stat cards in the bottom workshop (`Attack`, `Defense`, `Utility`) |
| **Trigger EMP Shockwave** | Click the **EMP** button next to the HP bar, then click inside the arena |
| **Toggle Battle Speed** | Click the `1× / 2×` speed toggle in the top bar (unlocked in Core Workshop) |
| **Pause / Menu** | Click the Pause button or press `Esc` |

<br />

## 🚀 Run locally

### Option 1 — Play instantly in the browser
Open [**https://yellowcore.aaammmmoradali-4oqgv.arvanedge.ir/**](https://yellowcore.aaammmmoradali-4oqgv.arvanedge.ir/) — works on desktop and mobile with zero installation.

### Option 2 — Run the Godot 4.7 project
1. Clone this repository:
   ```bash
   git clone https://github.com/AliMoradpourArani/YELLOWCORE.git
   ```
2. Open **Godot 4.7+** (standard GDScript build, GL Compatibility renderer).
3. Click **Import**, select `project.godot`, and press **F5** (`res://scenes/main.tscn`).

### Option 3 — Build the HTML5 Edge bundle
```bash
node edge/build_worker.js
```
Packs `edge/game.html` and the ArvanCloud Edge worker routes (`/`, `/health`, `/top`, `/score`, `/referral/claim`, `/referral/status`) into `edge/arvan_worker.js` and `build/edge/yellowcore-worker.upload.js`.

<br />

## 🏗️ Architecture & project structure

- **Single source of truth (`Balance` & `Stats`)**: All weapon damage, fire intervals, wave scaling, interest caps, and upgrade prices are calculated centrally in [`scripts/core/balance.gd`](scripts/core/balance.gd) and [`scripts/core/stats.gd`](scripts/core/stats.gd) so HUD readouts and simulation always match.
- **Screen-proportional world scaling**: [`scripts/game/game.gd`](scripts/game/game.gd) and `Stats.world_scale_for_ref()` dynamically scale arena dimensions, core radius, enemy sizes, and speeds across portrait phones (`390×844`) and widescreen desktops (`1280×720+`).
- **Automated QA suites**: Includes [`tests/checks.gd`](tests/checks.gd) (unit/invariant checks), [`tests/visual_qa.gd`](tests/visual_qa.gd) (multi-resolution screenshot harness), and [`tests/playthrough_analyzer.gd`](tests/playthrough_analyzer.gd) (full campaign simulation across 4 player strategies).

```text
YELLOWCORE/
├── project.godot                  # Godot 4.7 config, autoloads (Save, Snd, Board), GL Compatibility
├── assets/icons/                  # Vector reactor icon & promotional thumbnail art
├── docs/                          # Dedicated GitHub Pages showcase & curated screenshots
├── edge/
│   ├── game.html                  # Standalone 1:1 HTML5 Canvas edition
│   ├── arvan_worker.js            # ArvanCloud Edge worker + Baserow REST API
│   └── build_worker.js            # Single-file HTML5 + worker packer
├── scenes/                        # Main entry scene (main.tscn)
├── scripts/
│   ├── core/                      # balance.gd, stats.gd, save_manager.gd, sound_fx.gd, leaderboard.gd
│   ├── game/                      # game.gd, reactor.gd, enemy.gd, bullet_layer.gd, fx.gd, intro_cutscene.gd
│   └── ui/                        # main_menu.gd, hud.gd, upgrade_panel.gd, card_panel.gd, dialogs.gd, ...
└── tests/                         # checks.gd, visual_qa.gd, playthrough_analyzer.gd
```

<br />

<div align="center">

**Built with Godot 4.7, procedural geometry, and ArvanCloud Edge.**

[▶ Play YELLOWCORE](https://yellowcore.aaammmmoradali-4oqgv.arvanedge.ir/) · [🌐 Dedicated Game Page](https://alimoradpourarani.github.io/YELLOWCORE/) · [← Back to Ali Moradpour Arani](https://github.com/AliMoradpourArani)

</div>
