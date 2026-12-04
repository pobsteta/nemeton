//! Suivi recursif par pixel du moteur FORDEAD natif (spec 075, etape 3).
//!
//! Memes regles que le repli R `.fordead_suivi_r()` (R/fordead_natif_noyau.R), elles-memes celles
//! de fordead 2.1.1 (`workflow.py:1231-1451`) : compteur v2 borne a [0, 3], statut d'anomalie non
//! definitif, sol nu definitif, detections consecutives en uint8 (repli sur la valeur precedente
//! sous masque), indice de stress selon le CODE (`(ci_prev * (n - 1) + 2 * diff) / (n + 1)`),
//! plancher a 0, relecture float32. Les matrices sont en ordre colonne (pixel i, date k : i + k * np).

const NMAX: i32 = 3;

/// Arrondi a la precision simple (relecture d'une couche float32 ecrite).
#[inline]
fn f32r(x: f64) -> f64 {
    (x as f32) as f64
}

/// Un pas du compteur v2 et de son statut. `prec` vaut None au premier pas.
#[inline]
fn compter(flag: i32, masque: bool, prec: Option<(i32, i32)>, definitif: bool) -> (i32, i32) {
    match prec {
        None => {
            let c = if masque { 0 } else { flag };
            (c, (c == NMAX) as i32)
        }
        Some((cp, sp)) => {
            let delta = if masque { 0 } else if flag == 1 { 1 } else { -1 };
            let c = (cp + delta).clamp(0, NMAX);
            let mut s = sp;
            if c == NMAX && sp == 0 {
                s = 1;
            }
            if !definitif && c == 0 && sp == 1 {
                s = 0;
            }
            (c, s)
        }
    }
}

/// Sortie : np x ns pour chaque couche, dans l'ordre
/// anomaly_count, anomaly_confirmed, stop_count, stop_confirmed, consecutive_detections (entiers),
/// puis anomaly_index (reel).
pub struct Suivi {
    pub entiers: [Vec<i32>; 5],
    pub indice: Vec<f64>,
}

pub fn suivi(flag: &[i32], inv: &[i32], stp: &[i32], dev: &[f64], np: usize, ns: usize) -> Suivi {
    let mut entiers: [Vec<i32>; 5] = std::array::from_fn(|_| vec![0; np * ns]);
    let mut indice = vec![0.0; np * ns];
    for i in 0..np {
        let (mut a, mut s, mut n, mut ci) = (None, None, 0i32, 0.0f64);
        for k in 0..ns {
            let j = i + k * np;
            let m = inv[j] != 0;
            let pa = compter(flag[j], m, a, false);
            let ps = compter((stp[j] != 0) as i32, m, s, true);
            let nk = if a.is_none() {
                pa.1
            } else if m {
                n
            } else if pa.1 == 1 {
                (n + 1) % 256
            } else {
                0
            };
            let d = f32r(dev[j]);
            let mut cik = if a.is_none() {
                if nk != 0 { d } else { 0.0 }
            } else if m {
                ci
            } else if nk != 0 {
                (ci * (nk as f64 - 1.0) + d * 2.0) / (nk as f64 + 1.0)
            } else {
                0.0
            };
            if cik.is_nan() || cik < 0.0 {
                cik = 0.0;
            }
            cik = f32r(cik);
            entiers[0][j] = pa.0;
            entiers[1][j] = pa.1;
            entiers[2][j] = ps.0;
            entiers[3][j] = ps.1;
            entiers[4][j] = nk;
            indice[j] = cik;
            a = Some(pa);
            s = Some(ps);
            n = nk;
            ci = cik;
        }
    }
    Suivi { entiers, indice }
}
