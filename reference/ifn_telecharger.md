# Download the raw French NFI export

Fetches the IGN annual export archive and caches it in `dest_dir`. An
archive already present is reused, never re-downloaded silently and
never by asking the user a question — see the note below.

## Usage

``` r
ifn_telecharger(dest_dir = .ifn_cache_dir(), campagne = NULL, force = FALSE)
```

## Arguments

- dest_dir:

  Directory holding the cached archive. Created if needed. See the cache
  section below for the default.

- campagne:

  Campaign year to fetch: a single year, 2005 or later. `NULL` (default)
  resolves the most recent one via
  [`ifn_campagne_disponible`](https://pobsteta.github.io/nemeton/reference/ifn_campagne_disponible.md).

- force:

  Re-download even when the archive is already cached. A cached archive
  that cannot be read back (truncated download) is discarded and
  downloaded again; a download is written to a temporary file and moved
  into place only once its zip directory reads back.

## Value

The path to the cached `.zip`, invisibly, with attributes `campagne`,
`millesime`, `date` (modification time of the archive, `POSIXct`) and
`hors_ligne` (`TRUE` when the server was unreachable and the cached
archive was used).

## Non-interactive by design

`FrenchNFIfindeR::get_NFI()` calls
[`readline()`](https://rdrr.io/r/base/readline.html) when raw data is
already on disk, asking whether to reuse or re-download. That blocks in
any non-interactive context — a `future` worker, a CI job, a scheduled
build — which is exactly where a download step belongs. Here the choice
is an argument: `force = FALSE` reuses, `force = TRUE` re-downloads.

## Durable cache

The archive (about 65 MB) is kept across R sessions. By default it lives
in `file.path(tools::R_user_dir("nemeton", "cache"), "ifn")`; set
`options(nemeton.ifn_cache = "<dir>")` to use another folder. To free
the space, delete that folder (or the `.zip` inside it): the next call
downloads again. A given campaign is downloaded once; a newer published
campaign is a new file.

When the IGN server cannot be reached (offline, server down) and a valid
archive is already cached, the most recent cached campaign is used, with
a message saying so; without any cached archive the error is unchanged.

## Lifecycle

Stable: covered by the 1.0 API contract (spec 057).

## Examples

``` r
if (FALSE) { # \dontrun{
zip <- ifn_telecharger(file.path(tempdir(), "ifn"))
} # }
```
