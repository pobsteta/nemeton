% Please edit documentation in R/vr_contrat.R
\name{lire_paquet_flux}
\alias{lire_paquet_flux}
\title{Read a flux package (contract 1.0)}
\usage{
lire_paquet_flux(chemin)
}
\arguments{
\item{chemin}{Path of the package directory, or of a flat \code{.zip}.}
}
\value{
A list with \code{contrat} (descriptor metadata), \code{flux}, \code{prelevements},
\code{correspondance_ugf}, \code{correspondance_essences} (data frames or \code{NULL}) and
\code{ecartes} (ids of replaced entries).
}
\description{
Reads and validates a Frictionless Data Package of financial flows
(\code{datapackage.json}, \code{flux.csv}, \code{prelevements.csv}, \code{correspondance_ugf.csv})
following the exchange contract 1.0 of spec 076. Resources and paths come
from the descriptor, never from file names. The reader validates everything
itself (the \code{frictionless} package is not required) and never corrects a
value. Errors carry classes \code{nemeton_vr_contrat_*}; entries replaced by a
correction (\code{corrige_id}) are dropped.
}
