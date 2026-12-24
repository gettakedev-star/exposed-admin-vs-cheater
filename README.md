# EXPOSED! Admin vs. Cheater (Roblox)

A Minecraft-inspired asymmetric social-deduction mining game for Roblox:
- **Admin:** Vanish & fly through walls (`[V]`), plant organic multi-block Bait Diamond Veins (`[B]`), inspect mining trails (`[T]`), and hover + Ban Hammer Smash (`[LMB]`) suspects straight into the **Supreme Courtroom**.
- **Cheater:** Use timed Hack Client abilities — **X-Ray Pulse (`[X]`)**, **Fast Mine (`[F]`)**, and **Speed + Reach (`[G]`)** — to hit the **1,800 Coin Quota** without getting caught.
- **Normal Digger:** Mine ores toward the **600 Coin Quota**, flag suspicious miners (`[R]`), and vote **GUILTY** or **INNOCENT** in the no-text **Supreme Courtroom**.

---

## Project Structure (Rojo-Ready)

```text
src/
├── ReplicatedStorage/Modules/
│   ├── AbilityIconFactory.luau       # 3D ViewportFrame voxel icons for the ability hotbar
│   ├── AudioHelper.luau              # Modern AudioPlayer + Wire 2D/3D SFX helper
│   └── GameConfig.luau               # Shared quotas, ores, timed cooldowns, shop & SFX IDs
├── ServerScriptService/
│   ├── BotMinerService.luau          # Blocky NPC miner bots, AI Cheater, and Courtroom Jury
│   ├── GameManager.server.luau       # Rounds, roles, telemetry, timed abilities, Courtroom & Shop
│   └── VoxelMineService.luau         # Lag-free surface-reveal voxel mine & organic Bait Veins
└── StarterPlayer/StarterPlayerScripts/
    ├── GameHUDController.client.luau       # Top bar, bottom-center icon hotbar, Courtroom & Shop UI
    └── GameplayWorldController.client.luau # Mining, X-Ray highlights, Admin hover/smash & flight
```

> **Note:** 3D world geometry (`Lobby`, `Courtroom`, `Assets/Tools`, `Assets/OreTemplates`, `Remotes`, `Inputs`) lives in the Roblox Cloud place (`Place ID: 80970873036980`). `default.project.json` sets `"$ignoreUnknownInstances": true` so syncing code with Rojo never overwrites your 3D builds.

---

## How to Collaborate with a Friend

### 1. Real-Time 3D Map Collaboration (Roblox Team Create)
1. In **Roblox Studio**, click **Collaborate** (top right) → invite your friend's Roblox username with **Edit** access.
2. Both of you can build/edit the 3D Lobby, Courtroom, Ore Models, and Tools together live!

### 2. Code Collaboration via GitHub + Rojo
1. Clone this repository:
   ```bash
   git clone https://github.com/gettakedev-star/exposed-admin-vs-cheater.git
   cd exposed-admin-vs-cheater
   ```
2. Install **Rojo** (optional, for live syncing scripts into Studio):
   - Install the free **Rojo** plugin in Roblox Studio (Creator Store).
   - Install the Rojo CLI via [Rokit](https://github.com/rojo-rbx/rokit) or [Rojo Releases](https://github.com/rojo-rbx/rojo/releases).
3. Run `rojo serve` in this folder and click **Connect** in Studio's Rojo plugin to sync `src/` directly into Studio!
4. Everyday Git workflow for you & your friend:
   ```bash
   git pull origin main          # Grab your friend's latest script changes first
   git checkout -b feat/my-idea  # Make a branch for your feature
   git add .
   git commit -m "Describe your change"
   git push -u origin feat/my-idea
   ```
   Then open a Pull Request on GitHub and merge into `main`!
