# Runtime artwork verification

## Production source availability (A1)

The production downloader checked one reviewed carrier for each of the 1,186 distinct pins in `61e9616110fc14be4f9381a2270bdcb8f7b0229fbec9faaff91e25ba2ac4c2d8`. The gaming gate stayed clear. The check used Targrid's fixed `Accept`, `Accept-Encoding: identity` and `User-Agent: Targrid/1` headers and the production host, redirect, body and aggregate limits. The downloader admitted 1,068 exact originals and 118 authorized PNG encodings. It refused none. The verified representations totaled 49,078,689 bytes. The check did not write to a player profile, change a pin or retain artwork files.

## Release-mode reproduction

`mise exec -- flutter test --no-pub --tags qualification test/maps/runtime_artwork_aot_test.dart --reporter expanded` passed. The test compiles a Dart AOT executable and runs the same plan, downloader, preparation and generation store that the app uses. It compares all map output paths and SHA-256 values with the committed pack. The canonical pass verifies the changed tile and transparent witness against their canonical hashes, then checks the other outputs against the original hashes.

| AOT pass | Maps | Output paths | Fake HTTP requests | Install time, not asserted |
|---|---:|---:|---:|---:|
| Original source bytes | 13 | 1,296 | 0 | 14.42 s |
| Independently re-encoded PNG fixtures | 13 | 1,296 | 2 | 15.71 s |

## Offline failure and UI checks

- Fake HTTP refused other hosts, redirects, oversized bodies, aggregate overflow and wrong artwork hashes. The shared catalog reader tests still pass. The installer used its earlier Customs generation after cancellation and restart, and retained Factory, which committed before the cancellation.
- File-backed tests exercised a failed rename, a damaged verified generation, cache damage, competing writers, and a lease held by another Windows process. A restarted app rendered the installed artwork without requesting it again.
- Scoped analysis passed. The map and app consumer run passed 132 tests, including atomic scene replacement, marker refresh independence and unchanged saved pins. The Shell and Settings run passed 141 tests, including consent, postponement, failed preference writes, progress and retry. Both runs used offline fixtures; neither launched the desktop app or the game.

## Full offline gates

- `mise run analyze` found no issues.
- `mise run test` passed 3,973 app tests and 165 progress package tests after the first PR review round.
- `mise run maps:check` reproduced the committed pack byte for byte without changing the map toolchain or its versions.
- The proposal passed `mise run release-notes -- --check`, and the change passed `openspec validate add-runtime-map-art --strict`.

The [first-run dialog](first-run.png) and [Maps progress](maps-progress.png) screenshots came from the offline widget test. They do not show a live download or an owner's profile.

## PR review regressions

The 81-test review check passed. A refused scene keeps the previous map and shows a retry, an independently leased leftover does not prevent Customs from completing, and an interrupted map reuses the saved source without requesting it again. The indexed, greyscale and Adam7 fixtures reproduce the canonical bytes. The release executable still matched all 1,296 paths in both passes.

## Owner check

The first-run download on the owner's clean profile is unverified. It remains an M12 exit criterion for the owner, not a task in this change's checklist.
