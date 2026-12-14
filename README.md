# Bounce Coins

Fresh 3D foundation built around the original GLB assets.

## Original models
- `assets/models/marco_metalico.glb` — arena frame.
- `assets/models/moneda_corona.glb` — coin.
- `assets/models/plataforma_resortes.glb` — spring platform.

The previous 2D gameplay, economy, and UI scripts have been removed. The current scene loads the three original models directly and includes a simple visual bounce test to verify their placement and animation. This is a foundation, not the finished game.

## Build
Open with Godot 4.4.1 and export using the Android preset. Pushes to `main` trigger the Android APK workflow.
