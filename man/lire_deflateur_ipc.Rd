\name{lire_deflateur_ipc}
\alias{lire_deflateur_ipc}
\title{Read the CPI deflator (spec 076)}
\usage{
lire_deflateur_ipc(fichier = NULL)
}
\arguments{
\item{fichier}{Path of a CSV file (UTF-8) in the same format, or \code{NULL}
(default) for the series shipped with the package.}
}
\value{
A data frame with \code{annee} (integer), \code{indice}, \code{serie_id},
\code{source} and the optional columns present in the file.
}
\description{
Reads the annual consumer price index used to express the flows of a
ledger in constant euros of the year of the second inventory. By default
it reads the INSEE series shipped with the package
(\code{inst/extdata/deflateur_ipc.csv}: idBank 001764363, annual mean, base
2015 = 100, all households, France, 1990-2025). A caller may give their own
series, in the same format.
}
\details{
Columns: \code{annee}, \code{indice}, \code{serie_id}, \code{source} (required, never empty),
and optionally \code{url}, \code{date_extraction}. A file without \code{serie_id} or
\code{source} is refused (class \code{nemeton_vr_deflateur_invalide}). Years with no
index are never extrapolated: using one gives the error
\code{nemeton_vr_deflateur_manquant}. The INSEE series stops in December 2025:
for a second inventory in 2026 or later, the 2026 mean and the base 2025
link published by INSEE are needed (never computed here).
}
\examples{
d <- lire_deflateur_ipc()
d[d$annee \%in\% c(2015, 2025), c("annee", "indice")]
}
