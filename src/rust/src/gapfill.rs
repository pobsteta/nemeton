//! Gap-filling lineaire a la regle d'OTB `ImageTimeSeriesGapFilling` (spec 074,
//! section 4), un pixel a la fois. Comportement decrit, pas de code copie.
//! Le repli R (`R/reconfort_natif_gapfilling.R`) doit rendre les memes valeurs.

fn convertir(x: f64, mode: i32) -> f64 {
    match mode {
        0 => x.trunc(),
        1 => (x + 0.5).floor(),
        _ => x,
    }
}

/// `valeurs`/`valide` : colonnes (n pixels x j dates d'entree, triees par date).
/// Sortie : colonnes (n pixels x g dates de sortie).
pub fn gapfill_lineaire(
    valeurs: &[f64],
    valide: &[i32],
    dates_obs: &[f64],
    dates_sortie: &[f64],
    n: usize,
    mode: i32,
) -> Vec<f64> {
    let j = dates_obs.len();
    let g = dates_sortie.len();
    let mut out = vec![0.0; n * g];
    // Nombre d'entrees rangees avant chaque sortie (entree <= sortie).
    let ks: Vec<usize> = dates_sortie
        .iter()
        .map(|&dg| dates_obs.iter().filter(|&&d| d <= dg).count())
        .collect();
    for i in 0..n {
        let ok = |c: usize| valide[c * n + i] != 0;
        for (gi, &dg) in dates_sortie.iter().enumerate() {
            let k = ks[gi];
            let p = (0..k).rev().find(|&c| ok(c));
            let s = (k..j).find(|&c| ok(c));
            let v = match (p, s) {
                (Some(p), Some(s)) => {
                    let (vp, vs) = (valeurs[p * n + i], valeurs[s * n + i]);
                    let (dp, ds) = (dates_obs[p], dates_obs[s]);
                    vp + (vs - vp) * (dg - dp) / (ds - dp)
                }
                (Some(p), None) => valeurs[p * n + i],
                (None, Some(s)) => valeurs[s * n + i],
                (None, None) => 0.0,
            };
            out[gi * n + i] = convertir(v, mode);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn interpolation_et_bords() {
        // dates 10, 20, 40 ; valeurs 100, (masque), 300 ; sorties 0, 10, 20, 30, 50
        let v = [100.0, 999.0, 300.0];
        let ok = [1, 0, 1];
        let r = gapfill_lineaire(&v, &ok, &[10.0, 20.0, 40.0], &[0.0, 10.0, 20.0, 30.0, 50.0], 1, 0);
        assert_eq!(r, vec![100.0, 100.0, 166.0, 233.0, 300.0]);
    }

    #[test]
    fn sans_date_valide() {
        let r = gapfill_lineaire(&[5.0], &[0], &[10.0], &[10.0, 20.0], 1, 0);
        assert_eq!(r, vec![0.0, 0.0]);
    }
}
