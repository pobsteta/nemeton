% Hand-written (no devtools::document()); source: R/vr_rotation.R
\name{temps_rotation_capital}
\alias{temps_rotation_capital}
\title{Capital rotation time, in volume and in value, gross and net of risk (spec 076, lot 3)}
\usage{
temps_rotation_capital(
  ugf,
  production = NULL,
  accroissement_diametre = NULL,
  prod_ifn = NULL,
  mortalite = NULL,
  mercuriale = NULL,
  aleas_rotation = NULL,
  parametres = NULL,
  production_args = NULL
)
}
\arguments{
\item{ugf}{One-row data frame in the style of P4 (\code{capital}, \code{gain_valeur},
\code{R1_norm} to \code{R4_norm}, optional \code{volume_m3_ha}, \code{capital_moyen},
\code{mode_delta}, \code{essence}, \code{ser}), or a \code{\link[=production_valeur]{production_valeur()}} result.}

\item{production}{List \code{central}, \code{bas}, \code{haut} (m3/ha/yr) and \code{nature}
(\code{mesuree} / \code{synthetique}; synthetic makes the status \code{indicatif}).}

\item{accroissement_diametre}{Increment table (see \code{\link[=production_valeur]{production_valeur()}}).}

\item{prod_ifn}{Alternative to \code{production}: a one-row IFN production.}

\item{mortalite}{Output of \code{\link[=ifn_mortalite]{ifn_mortalite()}}, or \code{NULL}.}

\item{mercuriale}{Prices by class and quality (\code{qualite}, optional \code{volume_m3}).}

\item{aleas_rotation}{Hazards withdrawn; \code{NULL} = the parameter file.}

\item{parametres}{As in \code{\link[=risque_valeur]{risque_valeur()}}.}

\item{production_args}{Optional list of arguments of \code{\link[=production_valeur]{production_valeur()}} (\code{inventaire_t1},
\code{tarif_volume}, \code{deflateur}, ...). With it, and a \code{mercuriale} with a \code{qualite} column, the reference
delta and \code{Vc_t1} are recomputed at the class price averaged by quality weighted by volume (D43, D101).
Without it, a \code{\link[=production_valeur]{production_valeur()}} result is used only if its prices equal that class price (else
\code{NA}, \code{prix_mercuriale_differents}).}
}
\value{
A list: \code{prix_classe} (class prices averaged by quality weighted by volume, D43; \code{NULL} when no
usable price list), \code{vol} (\code{brut}, \code{net_fond}, \code{net_risque}), \code{val} (\code{reference},
\code{mesure}, \code{net}), \code{m_fond}, \code{aleas_rotation}, \code{niveau}, \code{niveau_fond},
\code{statut}, \code{indicatif_raisons}.
}
\description{
Years needed for the production to renew the capital: \code{T = stock / flow},
the inverse of the operating rate. Every time is a list \code{bas} / \code{central} /
\code{haut} with a \code{raison} (\code{NA} when computed); a time that cannot be computed
is \code{NA} with its reason, never zero, negative or infinite.
}
\details{
\strong{Volume} (\code{vol}, needs \code{volume_m3_ha} in \code{ugf} and \code{production}):
\code{brut = V / P}; \code{net_fond = V / (P - m_fond V)}; \code{net_risque = V / (P - m_fond V - sum(ell) V)}.
The bounds use the low and high bounds of \code{production} and of \code{ell}. \code{m_fond} is
withdrawn once. No loss share in volume exists (\code{part_perdue_volume_absente}).

\strong{Value} (\code{val}): \code{reference = Vc / delta_ref} only with an increment table
AND a price list by class and quality (several qualities of one class need
\code{volume_m3} to be averaged, else \code{qualite_non_ventilee}); \code{mesure = Vc_moyen / delta_mes},
only with two inventories (else \code{second_inventaire_absent}); \code{net = Vc / (delta - losses withdrawn)}
following the mode of \code{delta} as in \code{\link[=risque_valeur]{risque_valeur()}}; \code{delta <= losses}
gives \code{NA} and \code{rotation_infinie}.

\strong{Hazards.} \code{aleas_rotation} lists the hazards withdrawn (default: \code{incendie},
\code{tempete}, \code{secheresse_sanitaire}); \code{abroutissement} is excluded unless listed.

\strong{Mortality} (\code{mortalite}): the output of \code{\link[=ifn_mortalite]{ifn_mortalite()}} as is, read by
\code{\link[=risque_valeur]{risque_valeur()}}. \code{NULL}: no \code{m_fond} withdrawn, status \code{indicatif}
(\code{ifn_mortalite_absente}). \code{niveau} and \code{niveau_fond} are returned.
}
