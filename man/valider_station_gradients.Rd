% Please edit documentation in R/station_gradients.R
\name{valider_station_gradients}
\alias{valider_station_gradients}
\title{Read and validate a \code{station-gradients-v1} contract}
\usage{
valider_station_gradients(chemin, tif = NULL)
}
\arguments{
\item{chemin}{Path to \code{station-gradients.json}.}

\item{tif}{Path to the GeoTIFF. \code{NULL} (default): the file named by the
\code{fichier} field of the contract, or \code{gradients.tif}, in the same folder.
\code{NA} skips the check of the bands.}
}
\value{
The contract, as a list, invisibly classed \code{station_gradients}.
Its \code{bandes} are kept as lists; use \code{\link[=moyenne_station_ugf]{moyenne_station_ugf()}} with
\code{contrat =} to carry \code{avant_traitement} into the result.
}
\description{
Reads the JSON contract written next to a station map (GeoTIFF with named
bands, for example the \code{hydric} and \code{bioclim} gradients of sylvostation),
validates it against \code{inst/schemas/station-gradients-v1.schema.json} and
checks that every declared band exists in the GeoTIFF next to it. Errors are
written in French: missing field, unknown schema version, missing band,
\code{bioclim} without axis parameters.
}
\details{
The versioning regime is the one of \code{deperis-v1}: \code{version_schema} is an
integer, an optional field may be added without changing the version, a
breaking change creates v2, and an unknown version is refused.
}
