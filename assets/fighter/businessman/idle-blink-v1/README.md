# Businessman idle blink v1

Approved two-frame idle set derived from the reviewed 2x1 candidate.

- `businessman-idle-open.png`: eyes open
- `businessman-idle-closed.png`: eyes closed
- Sheet: 2 x 1, 768 x 512 px
- Frames: 384 x 512 px
- Runtime behavior: open by default; a one-shot open-closed-open blink occurs after a randomized 3.5 to 7.5 second wait.
- Runtime scale: 0.26; sprite Y position: -63.44

The source artwork was generated from the approved candidate. Post-processing only
removed the chroma key, detected the cells, used one uniform scale, normalized the
anchor, packed the sheet, and split the two runtime frames.
