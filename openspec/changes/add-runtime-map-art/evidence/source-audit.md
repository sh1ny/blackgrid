# Source audit

The active v5 baseline was kept unchanged. With the gaming gate clear, the byte audit used one reviewed exact HTTPS carrier per required hash, without redirects. Of 1,186 source file pins, 1,064 matched (all ten SVGs and 1,054 PNGs), 122 differed, and none failed at HTTP. The audit also compared 789 other indexed URLs for two transparent witness hashes. None returned the original bytes; all returned the third committed transparent witness. The three committed witnesses decode to 256×256 with alpha zero throughout.

| Drawn PNGs with differing file hashes | First byte audit | Original bytes on recheck | RGB differences only where alpha is zero | Same decoded RGBA despite different bytes |
|---|---:|---:|---:|---:|
| Ground Zero (Ground Level dependencies) | 102 | 0 | 43 | 59 |
| Icebreaker | 4 | 4 | 0 | 0 |
| Labyrinth | 7 | 0 | 6 | 1 |
| Labs | 4 | 0 | 3 | 1 |
| Reserve | 3 | 0 | 2 | 1 |

No current drawn tile changed visible RGB or alpha. The first four Icebreaker variants were not reproduced; the CDN reports `Vary: accept, accept-encoding`. The owner chose to retain the committed bytes and derive exact canonical PNG pins from them, not from downloaded encodings. The install path uses fixed request headers. A1 still requires a pre-ship availability check with production admission and headers; this audit was read-only and did not verify first run on a clean profile.

## Independent pin proof

The offline pin generator read only committed originals and checked each original file hash against the manifest. Pillow 13.0.0 then independently decoded all 1,176 original PNGs and their freshly generated canonical files, including every transparent witness, and matched every canonical RGBA8 buffer and hash. None of the originals had color-profile or gamma chunks. The sidecar contains only the hashes and sizes; generated PNGs were deleted after comparison.

The distinct PNG bodies total 48,703,010 original bytes and 51,340,707 canonical bytes. The worst mixed set takes 52,432,309 bytes before the exact-only SVGs. This proof used no HTTP and did not update either artwork or the frozen source lock.
