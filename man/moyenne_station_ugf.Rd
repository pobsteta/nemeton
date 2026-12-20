% Please edit documentation in R/station_gradients.R
\name{moyenne_station_ugf}
\alias{moyenne_station_ugf}
\title{Mean of a station raster per management unit (UGF), with coverage}
\usage{
moyenne_station_ugf(ugf, raster, contrat = NULL, couverture_min = 0.5, id = NULL)
}
\arguments{
\item{ugf}{An \code{sf} object (any CRS).}

\item{raster}{A \code{SpatRaster} with named bands, or a path to a GeoTIFF.}

\item{contrat}{Optional contract read by \code{\link[=valider_station_gradients]{valider_station_gradients()}}.}

\item{couverture_min}{Minimal coverage, between 0 and 1 (default 0.5,
provisional: decision 6 bis of ADR 0007).}

\item{id}{Optional name of the column of \code{ugf} that identifies a UGF.
Default: the row number.}
}
\value{
A long \code{data.frame}, one row per UGF and band: \code{ugf}, \code{bande},
\code{moyenne}, \code{couverture}, \code{n_cellules} (cells with a value),
\code{avant_traitement}, \code{utilisable_covariable}.
}
\description{
Generic door for any station map with named bands (sylvostation gradients,
typopeuplement, external source). For each UGF and each band, returns the
mean over the covered cells, the coverage (share of the UGF area that
holds a value) and the number of cells.
}
\details{
The UGF are reprojected to the CRS of the raster, never the other way round
(via the internal \code{safe_extract()}). Below \code{couverture_min} the mean is \code{NA}:
a value is never filled in. A UGF outside the raster extent gets \code{NA} and a
coverage of 0. A part of a UGF that falls outside the raster extent counts
as not covered. The mean is weighted by the fraction of each cell inside the
UGF.

Bands whose \code{avant_traitement} is \code{"non"} in the contract are returned (for
display) but flagged \code{utilisable_covariable = FALSE}, so that the application
refuses them as covariates. Without \code{contrat}, \code{avant_traitement} is \code{NA}
and \code{utilisable_covariable} is \code{NA}. \code{effet_gestion()} is not changed.
}
