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
\code{R4_norm}; optional \code{essence}, \code{ser} (upper-cased before use; lower case
accepted), \code{greco} (else the letter of the SER), \code{composition}, \code{mode_delta}.
(\code{p4_capital} and \code{p4_gain_valeur} are read when \code{capital} / \code{gain_valeur}
are absent.)}

\item{production}{Reserved (output of \code{\link[=production_valeur]{production_valeur()}}); not read yet.}

\item{bilan}{Output of \code{\link[=bilan_valeur_risque]{bilan_valeur_risque()}} on the same package: its \code{sinistres} table
gives the loss of each claim (\code{perte_totale_eur}).}

\item{sinistres}{Path of a flux package 1.1, or the result of \code{\link[=lire_paquet_flux]{lire_paquet_flux()}}, with its
\code{sinistres} resource (claims). Gives \code{calage_sommier} (Buhlmann credibility, Garwood
interval). The calibration is returned, not injected into \code{ell} nor the decision.}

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
A list: \code{lambda}, \code{d}, \code{portee} (\code{systemique} or \code{localisee} per
hazard, from \code{\link[=p4_parametres]{p4_parametres()}}), \code{ell} (\code{bas}, \code{central}, \code{haut}),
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
interval of \code{m_cata} carried by \code{k} is the only range after calibration.

\emph{Species.} The species code of the UGF is first translated to an ESPAR code
with the package tables (a code already ESPAR is kept; else \code{code_p4} of
\code{p4_prix_essences.csv}, \code{code_p1} of \code{ifn_espar_correspondance.csv}, then
the aliases of \code{vr_essence_espar.csv}, where \code{CHSE} = ESPAR 03); a code that
is not translated is still looked up as it is in \code{mortalite}. A code with no
line at all is not calibrated (P4 \code{ell} kept, reasons \code{calage_absent} and
\code{essence_sans_correspondance}, status \code{indicatif}).

\emph{Row of \code{mortalite}.} The \code{ser} of the UGF picks the row. A SER that is
unknown or absent from the output (reason \code{ser_inconnue}) takes the GRECO row
when the GRECO is known (column \code{greco} of \code{ugf}, else the letter of a SER
code such as \code{A11}), else the national row; never the SER of another region.
When the output holds only SER rows, they are averaged weighted by
\code{n_placettes} and \code{niveau} says it (\code{greco_agrege}, \code{national_agrege}). Without
a \code{ser} column in \code{mortalite}, the finest level then the most plots. For a
mixed UGF (list column \code{composition}, \code{essence} and \code{part_capital}), \code{k} is
the mean weighted by the share of capital. \code{m_fond} is never counted in a
hazard (it is withdrawn from \code{delta} in the \code{reference} mode only; without
\code{m_fond}, nothing is withdrawn and the decision is not \code{NA}). Without
\code{mortalite}, no hazard is calibrated (reason \code{ifn_mortalite_absente}).

\strong{Hazards.} The four hazards of P4 enter \code{ell} and the decision, including
\code{abroutissement} (not calibrated); it is excluded by default only from the
rotation (\code{aleas_rotation}, spec 4.9), a later mission.

\strong{Mode of \code{delta}} (column \code{mode_delta} of \code{ugf}, default \code{p4}): \code{p4},
\code{reference}, \code{mesure_avec_sinistres}, \code{mesure_sans_sinistres}; the losses
withdrawn follow the table of section 4.4.

\strong{Calibration on the claims (mission 251).} \code{calage_sommier} gives the observed
severity \code{d_obs} (per event, \code{perte_totale / (Vc_avant x S)}, forest scale for a
systemic hazard), the observed frequency of a localised hazard (UGF-years hit /
observed, Garwood interval), the Buhlmann credibility (\code{k_freq}, \code{k_sev}) and
\code{s_obs}. It needs \code{annees_observees} (else \code{periode_observation_absente}) and the
losses of \code{bilan}. It is \strong{returned, not injected} into \code{ell} nor the decision
(\code{statut} says \code{calage_non_injecte_dans_ell}).
}
