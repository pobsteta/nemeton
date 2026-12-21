% Please edit documentation in R/vr_rotation_blocs.R
\name{temps_rotation_blocs}
\alias{temps_rotation_blocs}
\title{Capital rotation time by block of UGF (spec 076, lot 3)}
\usage{
temps_rotation_blocs(ugf, rotations)
}
\arguments{
\item{ugf}{Data frame, one row per UGF. Expected columns: \code{id_ugf} (optional,
row number otherwise), \code{essence} (main species), \code{type_peuplement} (stand
type), \code{carhab} (CarHab class, optional), \code{surface_ha} (area, weights).}

\item{rotations}{List of \code{\link[=temps_rotation_capital]{temps_rotation_capital()}} results, one per row of
\code{ugf} and in the same order; or named by \code{id_ugf}. An element that is not a
result (for example a \code{try-error} or \code{NULL}) counts as a failed UGF.}
}
\value{
A list: \code{blocs} (one row per block: \code{cle_bloc} (neutral unique key, language-free, links \code{rotation} to \code{blocs}), \code{bloc} (readable unique label, CarHab origin shown), \code{essence}, \code{type},
\code{type_source} ("type", "carhab" or "inconnu"), \code{remarque}, \code{n_ugf}, \code{surface_ha},
\code{ugf}) and \code{rotation} (one row per block and time: \code{cle_bloc}, \code{bloc}, \code{temps}, \code{bas},
\code{central}, \code{haut}, \code{n_comptees}, \code{n_ugf}, \code{surface_couverte_ha},
\code{surface_ha}, \code{statut}, \code{raison}).
}
\description{
Groups UGF into \strong{blocks} (UGF sharing the same hazards) and returns the
capital rotation time of each block, from the per-UGF results of
\code{\link[=temps_rotation_capital]{temps_rotation_capital()}}. Nothing is recomputed: neither
\code{\link[=temps_rotation_capital]{temps_rotation_capital()}} nor \code{\link[=simulation_rotation]{simulation_rotation()}} change.
}
\details{
\strong{Block} = same main species \strong{and} same stand type (a cross, not one or the
other). When the stand type is missing (\code{NA} or empty), the UGF takes its
\strong{CarHab class} instead, and the output says so (\code{type_source = "carhab"}).
Without type nor CarHab the block is "species, unknown type"
(\code{type_source = "inconnu"}). A missing species gives separate "unknown species" blocks, crossed by type like the others. This function does not read CarHab: the class comes as a
column of \code{ugf}.

\strong{Aggregation: area-weighted mean of the times} (as the regret in EUR/ha,
D113), for each of the six times (\code{vol_brut}, \code{vol_net_fond}, \code{vol_net_risque},
\code{val_reference}, \code{val_mesure}, \code{val_net}) and each bound. \strong{Limit}: a block mixing a 20-year and an 80-year time gives 50, not the time of its summed capital. The ratio of sums
(capital / flow) needs data the per-UGF results do not hold. A UGF whose time is
\code{NA}, failed or without positive surface does not enter the mean; the block
gives the number of UGF counted over the total and the covered surface. The
\code{raison} lists \code{ugf_exclues} and the union of the \code{indicatif_raisons} of the counted UGF. The
status is \code{indicatif} when any UGF is, or when one was left out. A named \code{rotations} must match \code{id_ugf} exactly (error \code{nemeton_vr_rotation_blocs}); unnamed, it is paired by position.
}
