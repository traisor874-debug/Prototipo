# Bounce Coins

A portrait 3D incremental arcade game built around the supplied original GLB models.

## Gameplay
- A small 3D crown coin falls and tumbles around all three axes.
- The spring pad sits directly above the lower horizontal beam; its width is constrained to that beam section only.
- Each landing applies a fresh, controlled bounce impulse. Bounce height varies between 43% and 85% of the playable cage height.
- Side travel is constrained to the frame's measured interior span; a recovery reset prevents a lost coin.
- Earn coins from bounces, build combos, upgrade the spring multiplier, and purchase another launch.
- Progress is saved locally on the device/browser.

## Original assets
- `assets/models/marco_metalico.glb` — arena frame.
- `assets/models/moneda_corona.glb` — coin.
- `assets/models/plataforma_resortes.glb` — spring pad.

## Build and preview
- Godot 4.4.1.
- Portrait viewport: 720 × 1280.
- Web preview is published by GitHub Actions to GitHub Pages.
- Android APK is built with the manual Android workflow.
