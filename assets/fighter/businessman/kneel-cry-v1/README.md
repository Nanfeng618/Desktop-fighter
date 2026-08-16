# Kneel Cry v1

- Runtime frames: `businessman-kneel-cry-frame-01.png` and `businessman-kneel-cry-frame-02.png`
- Review sheet: `businessman-kneel-cry-v1-sheet.png`
- Canvas: `384 × 512`
- Shared floor baseline: `y = 512`
- Runtime playback: looping, `3 FPS`
- Facing: the visual parent mirrors the same frames for left-facing playback

The runtime frames are exact 1:8 nearest-neighbor downscales of the two
user-adjusted `3072 x 4096` native-alpha PNGs. The full source canvas is mapped
directly to `384 x 512`; the asset builder performs no automatic alignment,
color keying, background removal, hair repair, or mouth compositing. The
adjusted y=4096 source baseline therefore becomes the runtime y=512 baseline.

Regenerate and re-check the assets with:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\prepare_l_kneel_assets.ps1
```
