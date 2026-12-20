# Read and validate a `station-gradients-v1` contract

Reads the JSON contract written next to a station map (GeoTIFF with
named bands, for example the `hydric` and `bioclim` gradients of
sylvostation), validates it against
`inst/schemas/station-gradients-v1.schema.json` and checks that every
declared band exists in the GeoTIFF next to it. Errors are written in
French: missing field, unknown schema version, missing band, `bioclim`
without axis parameters.

## Usage

``` r
valider_station_gradients(chemin, tif = NULL)
```

## Arguments

- chemin:

  Path to `station-gradients.json`.

- tif:

  Path to the GeoTIFF. `NULL` (default): the file named by the `fichier`
  field of the contract, or `gradients.tif`, in the same folder. `NA`
  skips the check of the bands.

## Value

The contract, as a list of class `station_gradients`. Its `bandes` are
kept as lists; use
[`moyenne_station_ugf()`](https://pobsteta.github.io/nemeton/reference/moyenne_station_ugf.md)
with `contrat =` to carry `avant_traitement` into the result.

## Details

The versioning regime is the one of `deperis-v1`: `version_schema` is an
integer, an optional field may be added without changing the version, a
breaking change creates v2, and an unknown version is refused.

The check of the grid (origin `xmin`/`ymax`, resolution, dimensions
against the GeoTIFF) tolerates half a cell.

Unlike `deperis-v1`, whose reader accepts higher versions and ignores
what it does not know, an unknown `version_schema` is refused here: a v2
is a breaking change, and a v1 reader must not read it.
