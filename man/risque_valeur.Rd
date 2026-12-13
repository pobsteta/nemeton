% Hand-written (no devtools::document()); source: R/vr_risque.R
\name{risque_valeur}
\alias{risque_valeur}
\title{Risk of a forest: lambda, d, loss given a disaster and the decision rule (spec 076, lot 3)}
\usage{
risque_valeur(
  ugf,
  production = NULL,
  bilan = NULL,
  sinistres = NULL,
  mortalite = NULL,
  parametres = NULL,
  taux_proprietaire = NULL,
  statut_foret = NULL,
  date_calcul = NULL
)
}
\arguments{
\item{ugf}{Data frame, one row per UGF: \code{id_ugf}, \code{vocation}, \code{capital} (Vc,
EUR/ha), \code{gain_valeur} (delta, EUR/ha/yr), \code{surface_ha}, \code{R1_norm} to
\code{R4_norm}; optional \code{essence}, \code{ser}, \code{composition}, \code{mode_delta}.
(\code{p4_capital} and \code{p4_gain_valeur} are read when \code{capital} / \code{gain_valeur}
are absent.)}

\item{production, bilan}{Reserved (output of \code{\link[=production_valeur]{production_valeur()}} and
\code{\link[=bilan_valeur_risque]{bilan_valeur_risque()}}); not read yet.}

\item{sinistres}{Reserved (claims file); not read yet.}

\item{mortalite}{Output of \code{\link[=ifn_mortalite]{ifn_mortalite()}} (columns \code{essence}, \code{m_fond},
\code{m_cata}, \code{m_cata_ic_bas}, \code{m_cata_ic_haut}, \code{niveau}, optional \code{r_ref}),
or \code{NULL}.}

\item{parametres}{\code{NULL}, a path, or a list merged over
\code{vr_risque_parametres.yml} (a \code{p4} element is passed to \code{\link[=p4_parametres]{p4_parametres()}}).}

\item{taux_proprietaire}{Owner rate \code{r}; \code{NULL} = the \code{taux_exige} of the
vocation (the decision is then that of P4).}

\item{statut_foret, date_calcul}{Recorded in the output.}
}
\value{
A list: \code{lambda}, \code{d}, \code{ell} (\code{bas}, \code{central}, \code{haut}),
\code{perte_si_sinistre}, \code{perte_si_sinistre_foret}, \code{perte_attendue_annuelle}
(\code{bas}, \code{central}, \code{haut}), \code{decision} (\code{bas}, \code{central}, \code{haut},
\code{affichee}, \code{decision_incertaine}, \code{mode_delta}, \code{ecart}), \code{calage} (\code{k},
\code{niveau}, \code{niveau_fond}, \code{source}), \code{calage_sommier},
\code{parametres_provisoires}, \code{statut}, \code{indicatif_raisons}. For one UGF the
per-hazard results are named vectors, for several a matrix (rows = UGF).
}
\description{
For each management unit (UGF) and each hazard, \code{lambda} is the yearly
probability of a disaster (\code{p_max} of \code{\link[=p4_parametres]{p4_parametres()}}), \code{d} the share of the
capital a disaster takes away (\code{part_perdue * (1 - R/100)}, as in P4) and
\code{ell = lambda * d} the expected yearly loss as a share of the capital. The
decision rule compares \code{delta / Vc} with \code{r} plus the losses not already in
\code{delta} (spec 076 lot 3, section 4.4), for the low, central and high bounds of
\code{ell}.
}
\details{
\strong{Calibration on the IFN.} With \code{mortalite} (the output of \code{\link[=ifn_mortalite]{ifn_mortalite()}},
used as is), the hazards \code{tempete} and \code{secheresse_sanitaire} are scaled by a
multiplier \code{k = m_cata / sum(p_max * part_perdue * (1 - R_ref/100))}, then
\code{ell = k * p_max * part_perdue * (1 - R/100)} with the R of the UGF. The
interval of \code{m_cata} carried by \code{k} is the only range after calibration. The
row of \code{mortalite} is chosen by the \code{ser} column of \code{ugf} when present, else
the finest level then the most plots. For a mixed UGF (list column
\code{composition}, \code{essence} and \code{part_capital}), \code{k} is the mean weighted by the
share of capital. \code{m_fond} is never counted in a hazard (it is withdrawn from
\code{delta} in the \code{reference} mode only). Without \code{mortalite}, no hazard is
calibrated (reason \code{ifn_mortalite_absente}).

\strong{Mode of \code{delta}} (column \code{mode_delta} of \code{ugf}, default \code{p4}): \code{p4},
\code{reference}, \code{mesure_avec_sinistres}, \code{mesure_sans_sinistres}; the losses
withdrawn follow the table of section 4.4.

\strong{Not done here.} The calibration on the claims file (\code{sinistres},
Buhlmann credibility) and the \code{pertes} account are left to a later mission:
\code{sinistres} and \code{bilan} are accepted and recorded, \code{calage_sommier$statut}
says \code{non_implemente}.
}
