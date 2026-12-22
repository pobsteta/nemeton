# Segment tree crowns on a Canopy Height Model

Delineates individual tree crowns from a CHM and returns one polygon per
crown with its apex height. This is the `houppier` layer consumed by the
Marculus marking application, where a stem's height is pre-filled by a
point-in-polygon on the GNSS position.

## Usage

``` r
segment_houppiers(
  chm = NULL,
  aoi = NULL,
  ws = 5,
  hmin = 5,
  algorithme = c("dalponte", "silva", "watershed", "lsms"),
  emprise = c("intersecte", "decoupe"),
  marge_m = NULL,
  resolution = 0.5,
  max_cells = 2e+07,
  h_range = c(1, 70),
  image = NULL,
  usage = c("martelage", "couvert"),
  lsms = list(),
  resolution_image = NULL,
  budget_s = 600,
  moteur_lsms = c("auto", "rust", "r", "otb")
)
```

## Arguments

- chm:

  Canopy Height Model: a `SpatRaster` or a path readable by
  [`terra::rast()`](https://rspatial.github.io/terra/reference/rast.html).
  Heights in **metres**, in a projected CRS.

- aoi:

  Optional `sf`/`sfc` clipping extent (typically the stand being
  marked). Reprojected to the CHM's CRS, then used to crop **and** mask.
  Cropping first is what bounds the memory of everything below.

- ws:

  Local-maximum search window, in metres. Roughly the crown radius of
  the dominant trees: too small splits a crown into several, too large
  merges neighbours.

- hmin:

  Minimum apex height, in metres. Below it, no tree is located.

- algorithme:

  `"dalponte"` (default), `"silva"`, `"watershed"` or `"lsms"`. The
  first two grow regions from located apexes; `"watershed"` ignores them
  and floods the inverted surface; `"lsms"` segments the orthophoto
  `image` by Large-Scale Mean-Shift, with no LiDAR and no external tool
  needed (see `moteur_lsms` and the LSMS section).

- emprise:

  How `aoi` is honoured. `"intersecte"` (default) segments on the AOI
  grown by `marge_m`, then keeps **whole** every crown that meets the
  AOI: a tree on the boundary is a tree, not a fraction of one.
  `"decoupe"` lets the AOI cut the raster, so boundary crowns are
  truncated — measured on Couchey, 4.7% of them, losing 29% of their
  area and 1.6 m of height. Use it only when a strict geometric clip is
  what you want.

- marge_m:

  Metres by which the AOI is grown before segmentation, so a crown
  standing on the boundary is complete. `NULL` (default) means `3 * ws`.
  Ignored when `emprise = "decoupe"`.

- resolution:

  Working resolution in metres (default `0.5`). Ignored when the CHM is
  already coarser.

- max_cells:

  Backstop cell cap for the working raster (default `2e7`). A CHM that
  is still too large after `resolution` is aggregated further. Not used
  by `algorithme = "lsms"`.

- h_range:

  Admissible apex heights, in metres (default `c(1, 70)`). Crowns
  outside are dropped rather than shipped — the phone rejects them.

- image:

  Orthophoto (IRC or RGB) as a `SpatRaster` or a path. **Required** by
  `algorithme = "lsms"`, which segments an image and not the CHM.
  Ignored by the other algorithms.

- usage:

  LSMS only. `"martelage"` (default) **requires** a CHM and fills
  `h_max` by a zonal max, as the CHM route does; without a CHM it
  refuses, because Marculus ignores any feature lacking a readable
  height – silently. `"couvert"` owns up to producing no height at all:
  crown area, stem density, canopy closure, and **no `h_max` column**
  (absent, not `NA`, so no consumer reads it as a missing measurement).

- lsms:

  LSMS only. Named list overriding `spatialr`, `ranger`, `minsize` and
  `tuile`, the tile side in pixels of the native engines (default 2000;
  it bounds memory and never changes the result). All are counted in
  **pixels**: rescale them with `resolution_image`. The defaults
  (`15 / 20 / 700`) are calibrated against the CHM route on the same
  window – 7.88 m median equivalent diameter against 8.04 m, a 2 percent
  gap (spec 051 section 3.3). They are *not* the OTB CookBook values,
  which over-segment by a factor of 15: at 2.4 m median diameter one
  segments crown facets, not trees. Calibration covers one stand type; a
  dense coppice will not want the same `spatialr`.

- resolution_image:

  LSMS only. Working resolution, in metres, for the image before
  segmentation. The single lever with an order-of-magnitude effect on
  cost: coarsening 0.20 m to 0.50 m multiplies the affordable area by
  about 6, at the cost of the spectral detail that justifies LSMS.

- budget_s:

  LSMS only. Compute budget in seconds (default 600). The job is
  estimated **before** segmenting and refused above the budget, with the
  pixel count that would fit. The estimate depends on the engine: the
  Rust core is far faster than OTB, the pure-R fallback far slower.

- moteur_lsms:

  LSMS only. `"rust"` is the native core, `"r"` its pure-R fallback
  (same labels, slow), `"otb"` an external Orfeo ToolBox found through
  `OTB_DIR`. `"auto"` (default) takes Rust when it is compiled (see
  [`nemeton_rust_disponible()`](https://pobsteta.github.io/nemeton/reference/nemeton_rust_disponible.md)),
  else OTB when installed, else R. The native engines take 1 to 8 bands,
  work by tiles, and skip the pixels outside the (grown) `aoi`. The
  number of Rust threads is the option `nemeton.lsms_fils` (default: all
  cores).

## Value

An `sf` of POLYGON, one row per crown, with:

- `houppier_id`:

  integer, 1..n, ordered by decreasing `h_max`.

- `h_max`:

  apex height in metres — the canonical Marculus name.

- `surface_m2`:

  crown area in square metres.

- `x_sommet`, `y_sommet`:

  apex position, in the CRS of the CHM (metres): the centre of the CHM
  cell holding `h_max`, inside the crown polygon. On equal heights, the
  first cell in raster order (northernmost, then westernmost) wins. With
  `usage = "couvert"`, present only when a `chm` is given (still no
  `h_max`); absent without a CHM, as there is no height to locate.

Zero crowns yields a zero-row `sf` with those columns, not `NULL`: the
caller writes an empty layer rather than a missing one.

## Details

**Working resolution is decided here, not by the caller.** A crown is 3
to 10 m across; segmenting a 0.20 m CHM neither adds silvicultural
information nor fits in memory — the Couchey CHM is 418 million cells.
The CHM is therefore aggregated to `resolution` (default 0.5 m) before
anything else, which divides the cost by 6 to 25, and further if the
result would still exceed `max_cells`.

The aggregation uses **`max`, not `mean`**: the apexes are precisely
what local-maximum detection looks for, and a smoothing statistic would
flatten them away. This costs a slight upward bias on `h_max` (the
tallest cell of each aggregate wins) — deliberate, and preferable to
losing a tree.

Heights are read back with a zonal statistic on the raster
([`terra::zonal()`](https://rspatial.github.io/terra/reference/zonal.html)),
never with a global
[`values()`](https://rspatial.github.io/terra/reference/values.html) or
[`extract()`](https://rspatial.github.io/terra/reference/extract.html):
the same innocent-looking call cost a 3 h 20 pipeline run on 2026-08-22.

Crowns may overlap, and that is not a defect: the marking application
keeps the tallest, the one whose apex physically dominates the operator.
No gap-filling is attempted either — a position inside no crown writes
nothing rather than guessing the neighbouring tree.

## Crowns without LiDAR (LSMS)

`algorithme = "lsms", usage = "couvert"` needs only an orthophoto,
typically the 0.20 m IGN IRC. The native engines port
`LargeScaleMeanShift` of Orfeo ToolBox 9.1.1 (CNES, Apache-2.0; Michel
et al. 2015,
[doi:10.1109/TGRS.2014.2330857](https://doi.org/10.1109/TGRS.2014.2330857)
): smoothing, segmentation at half the radii, merging of regions under
`minsize`.

**Mean-shift returns regions of homogeneous colour, not trees.** Shadows
come out as regions of their own and a crown may be split. Over a whole
forest (517 ha, 50 stands), with default settings, 3.2 percent of the
crowns drawn from the LiDAR HD CHM were matched (IoU above 0.5), against
2.0 percent for the same regions shifted at random. The number of
regions per hectare is set by `minsize`, not by the stand: do **not**
read it as a stem density, nor the total area as a canopy cover (open
ground is segmented too). See spec 051 section 11. An orthophoto and a
LiDAR CHM can also be metres apart, which `usage = "martelage"` does not
correct.

## Lifecycle

Stable: covered by the 1.0 API contract (spec 057).

## See also

[`extract_h_dom()`](https://pobsteta.github.io/nemeton/reference/extract_h_dom.md)
for the stand-level dominant height, which answers a different question
on the same raster.

## Examples

``` r
if (FALSE) { # \dontrun{
# Without LiDAR: outlines from the IRC orthophoto alone, no height
regions <- segment_houppiers(
  image = "irc_0_2m.tif", aoi = ugf, algorithme = "lsms", usage = "couvert"
)

crowns <- segment_houppiers(
  "cache/layers/opencanopy/chm_predicted_0_2m.tif",
  aoi = ugf, ws = 5, hmin = 5
)
sf::st_write(crowns, "marculus.gpkg", layer = "houppier", append = FALSE)
} # }
```
