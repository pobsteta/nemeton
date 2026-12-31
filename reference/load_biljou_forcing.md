# Acquire the BILJOU daily meteorological forcing for an AOI

Produce the `meteo` input of
[`regen_bilan_hydrique`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
— a daily forcing at the biljouR format (`date`, `doy`, `pet`, `rain`) —
over `years` for `aoi`, from SAFRAN (French primary) or ERA5-Land
(fallback). SAFRAN is fetched from the GéoSAS OGC API-EDR
(`safran-isba`, Météo-France SIM daily, **no authentication**) per unit
centroid; ERA5-Land uses mcera5 (needs a CDS key). Acquisition lives in
the core (rule \#1); the app only orchestrates and caches (pattern:
[`load_theia_source`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md),
spec 027 §10.2).

Returns a **named list of per-unit `meteo` data frames** (keyed by the
same sequential ids as
[`regen_bilan_hydrique`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)'s
grid points), directly consumable by `biljou_run_grid()`; or a single
`data.frame` when a shared `raw` series is passed. Degrades to `NULL`
when the source is unavailable (no biljouR, no CDS key, network failure,
AOI outside coverage) so the caller can fall back.

## Usage

``` r
load_biljou_forcing(
  aoi,
  years,
  source = c("safran", "era5"),
  cache_dir = NULL,
  era5_cache_dir = NULL,
  raw = NULL,
  points = NULL,
  latitude = NULL,
  altitude = 0,
  compute_pet = FALSE,
  progress_callback = NULL,
  ...
)
```

## Arguments

- aoi:

  An sf/sfc of the management units (their centroids are sampled).

- years:

  Integer year(s) to fetch: whole years between 1940 and the current
  year. Required unless `raw` is given (then `NULL` keeps every year).

- source:

  `"safran"` (default, France, GéoSAS OGC API-EDR, no key) or `"era5"`
  (fallback, mcera5, needs a CDS key).

- cache_dir:

  Directory for the ERA5 downloads (default a tempdir).

- era5_cache_dir:

  Directory for the ERA5 `.nc` files; `NULL` (default) uses `cache_dir`.
  Same argument as in
  [`regen_sensibilite`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md):
  files are named by rounded position and year, so it can be shared
  across projects.

- raw:

  Optional raw SAFRAN `data.frame` to convert instead of downloading
  (via
  [`safran_to_meteo`](https://pobsteta.github.io/biljouR/reference/safran_to_meteo.html))
  — the tested injection path.

- points:

  Optional pre-built `data.frame(id, lon, lat)` (defaults to the `aoi`
  centroids).

- latitude, altitude:

  Site latitude/altitude for PET when `raw`/ERA5 need a Penman estimate
  (`latitude` defaults to the AOI centroid).

- compute_pet:

  Passed to
  [`safran_to_meteo`](https://pobsteta.github.io/biljouR/reference/safran_to_meteo.html)
  (SAFRAN provides `ETP_Q`, so the default `FALSE` is used unless a
  Penman estimate is wanted).

- progress_callback:

  Optional function called at each step with a
  `list(current = <key>, ...)` payload (monitoring pattern). Keys:
  `"biljou:safran_unit"` (`i`/`n`/`id`), `"biljou:era5_download"`
  (`i`/`n`/`id`/`year`; while the batched ERA5 requests run, `i`/`n`
  count the monthly files completed, without `id`),
  `"biljou:era5_attente"`
  (`mois_i`/`mois_n`/`attente_file_s`/`etat_cds`, every 5 min while ERA5
  requests wait at the CDS), `"biljou:complete"` (`n_units`,
  `missing_ids`), `"biljou:unavailable"` (`reason`, `missing_ids`). The
  app maps these to bottom-right notifications during the forcing
  download. A callback error is never fatal.

- ...:

  Ignored (forward-compat).

## Value

A per-unit named list of `meteo` data frames (or a single `data.frame`),
or `NULL` on graceful degradation. Units whose SAFRAN request failed are
left out of the list, with a warning naming their ids.

## SAFRAN relay

GeoSAS is read first. When it does not answer (a 10 s probe, or two
failures in a row; remembered a few minutes for the R session), the same
SIM daily data are read from the Meteo-France yearly files on
data.gouv.fr (Licence Ouverte 2.0, about 140 MB per year), reduced once
into a machine-wide cache (`safran_sim/` under the nemeton global cache
directory). Set `options(nemeton.safran_source = "geosas")` or
`"meteo_france"` to force one. The result carries the attributes
`source` and `annees` (years actually returned; a year not published yet
is left out with a warning); failures warn with class
`nemeton_warning_safran_indisponible`.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

[`regen_bilan_hydrique`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md),
[`build_biljou_soil`](https://pobsteta.github.io/nemeton/reference/build_biljou_soil.md)
