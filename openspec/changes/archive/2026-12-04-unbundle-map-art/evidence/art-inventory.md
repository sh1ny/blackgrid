# Repository art inventory

The active pack cutover from `61e9616110fc14be4f9381a2270bdcb8f7b0229fbec9faaff91e25ba2ac4c2d8` removed the original source SVGs under `evidence/`, the prepared source and compiler SVGs, vectors and PNG tiles under `artwork/`, and the transparent PNG witnesses under `evidence/tile-alpha/`. Their path/hash inventory remains in the successor manifest. The same source index, calibration, marker inputs, labels, notice and terms remain available; the canonical PNG table has moved under the active generation with the same pins.

The following tracked screenshots contained map artwork and were removed from the current tree:

- `docs/screenshots/map.png`
- `docs/vision/mapscreen.png`
- `docs/qualification/m3/interchange-third-floor.png`
- `docs/qualification/m3/labs-first-level.png`
- `docs/qualification/m3/labs-marker-details.png`
- `docs/qualification/m3/labs-second-level.png`
- `docs/qualification/m3/labs-technical-level.png`
- `.impeccable/review/current/01-map-default.png`
- `.impeccable/review/current/02-map-marker-bubble.png`
- `.impeccable/review/current/03-map-help-dialog.png`
- `.impeccable/review/current/04-map-markers-browse.png`
- `.impeccable/review/current/05-map-pins-empty.png`
- `.impeccable/review/current/06-map-rail-marker-tiles.png`
- `.impeccable/review/current/07-map-rail-manual-search.png`
- `.impeccable/review/current/08-map-rail-saved-file-inputs.png`
- `.impeccable/review/current/17-map-narrow-960.png`

The remaining raster/vector inventory comprises independently authored marker glyphs and logo assets and their design candidates; Scanner, dialog and Quest captures without map artwork; the isolated first-run and Maps settings evidence; the synthetic floor-rail capture; and synthetic PNG decoder fixtures. Native OCR templates are separately tracked and credited game UI samples, not map artwork. Historical paths and hashes in text records are not copies of the artwork.

This change does not rewrite Git history or alter existing release tags.
