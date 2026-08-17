# Businessman jump v1

Approved jump and landing-effect assets.

- `businessman-jump-frame-01.png`: the single airborne pose used for the entire jump.
- `businessman-landing-dust-frame-01.png` through `04.png`: one-shot landing dust sequence.
- Runtime frame canvas: `576 x 512` RGBA.
- Runtime scale: `0.26`; sprite Y position: `-63.44`.
- Source floor baseline: `y = 500` for the jump root and every dust frame.
- Dust playback: four non-looping frames at `12 FPS` (about `0.33` seconds).
- Landing behavior: the character immediately reuses the approved idle sprite while the independent dust sprite plays behind it at the landing position.

The jump source and coherent four-frame dust strip were generated on a flat green chroma background. Post-processing removed the chroma key, applied one uniform character scale, normalized the floor anchor, normalized the dust sequence with one shared transform, and progressively reduced dust alpha across the four frames.

Source strips and QA previews remain in this folder for review but are excluded from Windows and macOS exports.
