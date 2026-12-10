# PROJECT AFTERMATH

A fully playable 3D physics-based destruction sandbox built in **Godot 4**, inspired by **Teardown** and **Garry's Mod**.

## Key Features

- **Physically Meaningful Structural Destruction (`StructuralSystem` + `DestructiblePiece`)**:
  - Automatic 3D structural adjacency graph with grounded foundation anchors.
  - Real-time **BFS support-connectivity solving** and **cantilever overhang / load-bearing stress failure** — knocking out load-bearing pillars causes upper stories to groan, lean, shear, and collapse organically in full rigid-body physics.
  - **Kinetic impact damage**: falling slabs and launched objects crush walls, shatter glass, and detonate fuel barrels on contact.
  - **Procedural fracture subdivision (`DebrisManager`)** turns broken structural elements into tumbling physical debris chunks with an adaptive performance budget.
- **Interactive Sandbox Compound (6 Zones)**:
  1. **Signal Watchtower** — 3-story reinforced concrete, brick, panoramic glass, steel control room & crane jib.
  2. **Timber & Glass Warehouse** — Steel frame, timber bays, floor-to-ceiling shatterable glass, crate stacks & explosives.
  3. **Brick Masonry Overpass** — 4 brick piers supporting a concrete span loaded with an elevated cargo rig & barrels beneath.
  4. **Domino Alley & Fuel Depot** — Toppling concrete/brick dominoes leading directly into a chain-reacting steel bay of barrels & propane rockets.
  5. **Elevated Steel Water Tower** — Tall steel stilts holding a multi-ton industrial water tank overhead.
  6. **Central Proving Pad** — Open hazard-bordered arena with starter props (iron wrecking ball, crates, test wall, barrels, propane tanks) ready for custom spawns.
- **7-Tool Destruction & Manipulation Arsenal**:
  1. **Physics Gun (`1`)** — Tractor beam grab/lift, scroll push/pull, `F` mid-air freeze, `RMB` high-velocity punt/gravity pulse.
  2. **Demolition Sledgehammer (`2`)** — Heavy melee structural sabotage.
  3. **Breaching Shotgun (`3`)** — 8-pellet kinetic spread (`LMB`) & heavy slug blast (`RMB`).
  4. **C4 Remote Charges (`4`)** — Stick up to 16 blinking charges onto static or moving surfaces (`LMB`) and detonate in a staggered cascade (`RMB`).
  5. **Rocket Launcher (`5`)** — High-velocity smoking RPG rockets with concussive shockwaves.
  6. **Tether Gun (`6`)** — Connect any two objects or structures with live elastic/taut physical cables (`LMB`) to rig pendulums and traps; clear cables (`RMB`).
  7. **Vortex Singularity Bomb (`7`)** — Implosion orb that swirls nearby debris, props, and barrels inward before erupting outward.
- **Emergent Chain Reactions**:
  - **Fuel Barrels** ignite and stagger-detonate neighboring drums in cascading fireballs.
  - **Pressurized Propane Tanks** rupture on impact and rocket wildly with jet thrust and sparks before exploding.
- **GMod-Style Spawn Menu (`Q`)**: Spawn 12 categorized explosives, physics props, and complete destructible prefab structures directly at your crosshair.
- **Time Dilation, Dynamic Atmospheres & Procedural Audio**:
  - Toggle **0.25x Slow-Motion (`T`)** with pitched-down spatial audio.
  - Cycle **Golden Hour**, **Storm Overcast**, and **Midnight Floodlights** lighting presets.
  - 100% procedural PBR materials (`MaterialLibrary`) and synthesized 16-bit WAV spatial 3D sound effects (`AudioManager`) — zero missing assets!
- **Desktop + Landscape Mobile Controls**:
  - Full mouse & keyboard controls plus auto-detected (or manually toggleable) **Landscape Touch Controls** featuring a floating virtual thumbstick (with outer-ring auto-sprint), right-side touch camera drag, contextual Fire/Alt/Jump buttons, and PhysGun Pull/Push/Freeze buttons.

## How to Play

1. Open the repository folder in **Godot 4.3+** (tested on **Godot 4.4.1**).
2. Press **F5** (Play Project) to launch `res://scenes/Main.tscn`.
3. Click **ENTER SANDBOX** on the live 3D title screen.

### Controls Summary

| Action | Desktop | Mobile (Landscape) |
| :--- | :--- | :--- |
| Move / Sprint | `WASD` + `Shift` | Left Floating Virtual Thumbstick (push outer ring to sprint) |
| Look | Mouse | Right-side Touch Drag |
| Jump / Crouch | `Space` / `C` (`Ctrl`) | `JUMP` Button |
| Primary / Secondary Tool | `LMB` / `RMB` | `FIRE` / `ALT` Buttons |
| Switch Tool | `1–7` or Mouse Wheel | Bottom Tool Hotbar |
| PhysGun Distance / Freeze / Rotate | Scroll / `F` / `R` | `PULL` / `PUSH` / `FREEZE` Contextual Buttons |
| Spawn Menu | `Q` | Top-Right `SPAWN` Button |
| Slow-Motion (0.25x) | `T` | Top-Right `SLOW-MO` Button |
| Reset Compound | `Backspace` | Top-Right `RESET` Button |
| Pause & Settings | `Esc` | Top-Right `MENU` Button |

## Browser & Mobile Web Build (`docs/`)

A ready-to-host **HTML5 / WebGL2 / WebAssembly** mobile-compatible build is exported in `docs/`:

- **Single-threaded WASM (`variant/thread_support=false`)**: Runs out of the box on **iOS Safari**, **Android Chrome**, **Firefox Mobile**, and desktop browsers without requiring `SharedArrayBuffer` / COOP / COEP headers.
- **Mobile-first Landscape Shell (`web/custom_shell.html`)**: Includes a custom animated loader, portrait-to-landscape rotate hint, one-tap Fullscreen + landscape lock button, and touch gesture guards (no pull-to-refresh or pinch-zoom).
- **PWA Landscape Manifest**: Can be added to a phone's Home Screen as a fullscreen landscape web app.
- **Auto-Touch Detection**: Automatically switches on the virtual thumbstick + multi-touch look + action buttons on mobile browsers or on the first screen tap.

### Hosting for Instant Mobile Play

- **GitHub Pages** (automatic): Push this branch to `main` and enable **Settings → Pages → Source: GitHub Actions** — [.github/workflows/deploy-pages.yml](.github/workflows/deploy-pages.yml) deploys `docs/` directly to an HTTPS URL playable from any phone browser.
- **Local / LAN testing on your phone**:
  ```bash
  python3 -m http.server 8080 --directory docs
  ```
  Then open `http://<your-computer-lan-ip>:8080` on your phone (same Wi-Fi) or upload the `docs/` folder to Netlify Drop, Cloudflare Pages, or itch.io.
- **Re-exporting from Godot 4**: Open the project in Godot 4.4+ and export using the preconfigured **`Web`** preset in `export_presets.cfg`.

## Automated Verification

Run the included headless physics & systems verification suite with Godot 4:

```bash
godot --headless --path . res://tests/VerificationRunner.tscn
```