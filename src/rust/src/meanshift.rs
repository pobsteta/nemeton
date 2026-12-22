//! Segmentation Large-Scale Mean-Shift (LSMS) d'une image, sans OTB (spec 051 section 9).
//!
//! Portage de l'application `LargeScaleMeanShift` d'Orfeo ToolBox 9.1.1 (CNES, Apache-2.0),
//! repris ici sous GPL-3 avec citation de la source. Algorithme : Michel, Youssefi et
//! Grizonnet (2015), IEEE TGRS 53(2), doi:10.1109/TGRS.2014.2330857.
//!
//! 1. lissage mean-shift, noyau uniforme sur la norme jointe espace + spectre
//!    (`otbMeanShiftSmoothingImageFilter.hxx`, seuil 0,1, 100 iterations, sans mode search) ;
//! 2. composantes 4-connexes des modes proches (`otbLSMSSegmentation.cxx`), avec la MOITIE des
//!    deux rayons : c'est ce que passe `otbLargeScaleMeanShift.cxx` ;
//! 3. fusion des petites regions (`otbLabelImageSmallRegionMergingFilter.hxx`), une passe par
//!    taille croissante, vers le voisin de moyenne la plus proche dans l'image d'ORIGINE.
//!
//! La vectorisation (etape 4 d'OTB) est faite par terra cote R. L'image tient en memoire : le
//! tuilage d'OTB, qui garantit le meme resultat, n'est pas repris. Le repli en R pur
//! (`R/houppiers_lsms_natif.R`) doit rendre les memes etiquettes.

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

const SEUIL: f64 = 0.1;
const MAX_ITER: usize = 100;
/// Valeur mise a la place des pixels manquants : trop loin de tout pour peser (poids 0).
const LOIN: f64 = 1e30;
const L: usize = 8;

/// `image` : bandes a la suite, chacune ligne par ligne (`larg * haut * nb` valeurs). Rend une
/// etiquette par pixel, 1..n dans l'ordre de lecture ; 0 pour un pixel manquant (NA dans une
/// bande au moins). `Err` si le nombre de bandes n'est pas entre 1 et 8.
pub fn segmenter(
    image: &[f64],
    larg: usize,
    haut: usize,
    nb: usize,
    spatialr: f64,
    ranger: f64,
    minsize: usize,
    fils: usize,
) -> Result<Vec<i32>, &'static str> {
    let n = larg * haut;
    let valide: Vec<bool> = (0..n)
        .map(|i| (0..nb).all(|k| image[k * n + i].is_finite()))
        .collect();
    let mut img = image.to_vec();
    for i in 0..n {
        if !valide[i] {
            for k in 0..nb {
                img[k * n + i] = LOIN;
            }
        }
    }
    let modes = match nb {
        1 => lisser::<1>(&img, &valide, larg, haut, spatialr, ranger, fils),
        2 => lisser::<2>(&img, &valide, larg, haut, spatialr, ranger, fils),
        3 => lisser::<3>(&img, &valide, larg, haut, spatialr, ranger, fils),
        4 => lisser::<4>(&img, &valide, larg, haut, spatialr, ranger, fils),
        5 => lisser::<5>(&img, &valide, larg, haut, spatialr, ranger, fils),
        6 => lisser::<6>(&img, &valide, larg, haut, spatialr, ranger, fils),
        7 => lisser::<7>(&img, &valide, larg, haut, spatialr, ranger, fils),
        8 => lisser::<8>(&img, &valide, larg, haut, spatialr, ranger, fils),
        _ => return Err("le nombre de bandes doit etre entre 1 et 8"),
    };
    let (mut lab, nreg) = composantes(&modes, &valide, larg, haut, nb, spatialr * 0.5, ranger * 0.5);
    fusionner(&img, &mut lab, nreg, larg, haut, nb, minsize);
    Ok(renumeroter(&lab))
}

/// Vecteur mean-shift au point `p` = (x, y, bandes...) : moyenne des ecarts sur la boule jointe.
#[inline(always)]
fn decalage<const B: usize>(
    img: &[f64],
    xs: &[f64],
    larg: usize,
    haut: usize,
    pos: [f64; 2],
    c: [f64; B],
    hs: f64,
    hr: f64,
) -> ([f64; 2], [f64; B]) {
    let n = larg * haut;
    let (is, ir) = (1.0 / (hs * hs), 1.0 / (hr * hr));
    let y0 = (pos[1] - hs).ceil().max(0.0) as usize;
    let y1 = (pos[1] + hs).floor().min(haut as f64 - 1.0) as usize;
    let (mut poids, mut sx, mut sy, mut sb) = (0.0, 0.0, 0.0, [0.0; B]);
    for y in y0..=y1 {
        let dy = y as f64 - pos[1];
        let reste = 1.0 - dy * dy * is;
        if reste < 0.0 {
            continue;
        }
        // Marge de 1e-6 : le test exact est `q <= reste`, plus bas.
        let demi = hs * reste.sqrt() + 1e-6;
        let x0 = (pos[0] - demi).ceil().max(0.0) as usize;
        let x1 = (pos[0] + demi).floor().min(larg as f64 - 1.0) as usize;
        if x1 < x0 {
            continue;
        }
        let (l, o) = (x1 - x0 + 1, y * larg + x0);
        let xx = &xs[x0..x0 + l];
        let b: [&[f64]; B] = std::array::from_fn(|k| &img[k * n + o..k * n + o + l]);
        let (mut aw, mut ax, mut ab) = ([0.0; L], [0.0; L], [[0.0; L]; B]);
        // Par blocs de taille fixe, une grandeur a la fois : le compilateur vectorise.
        let blocs = l / L;
        for m in 0..blocs {
            let t = m * L..(m + 1) * L;
            let xb: &[f64; L] = xx[t.clone()].try_into().unwrap();
            let bb: [&[f64; L]; B] = std::array::from_fn(|k| b[k][t.clone()].try_into().unwrap());
            let (mut dx, mut q, mut w) = ([0.0; L], [0.0; L], [0.0; L]);
            for j in 0..L {
                dx[j] = xb[j] - pos[0];
            }
            for k in 0..B {
                for j in 0..L {
                    let e = bb[k][j] - c[k];
                    q[j] += e * e;
                }
            }
            for j in 0..L {
                let t = q[j] * ir + dx[j] * dx[j] * is;
                w[j] = if t <= reste { 1.0 } else { 0.0 };
                aw[j] += w[j];
                ax[j] += w[j] * dx[j];
            }
            for k in 0..B {
                for j in 0..L {
                    ab[k][j] += w[j] * (bb[k][j] - c[k]);
                }
            }
        }
        for i in blocs * L..l {
            let dx = xx[i] - pos[0];
            let mut q = 0.0;
            for k in 0..B {
                let e = b[k][i] - c[k];
                q += e * e;
            }
            if q * ir + dx * dx * is <= reste {
                aw[0] += 1.0;
                ax[0] += dx;
                for k in 0..B {
                    ab[k][0] += b[k][i] - c[k];
                }
            }
        }
        let w: f64 = aw.iter().sum();
        poids += w;
        sx += ax.iter().sum::<f64>();
        sy += w * dy;
        for k in 0..B {
            sb[k] += ab[k].iter().sum::<f64>();
        }
    }
    if poids > 0.0 {
        sx /= poids;
        sy /= poids;
        for v in sb.iter_mut() {
            *v /= poids;
        }
    }
    ([sx, sy], sb)
}

/// Etape 1. Rend, par pixel, le deplacement (dx, dy) puis les bandes du mode, en simple
/// precision comme les images intermediaires d'OTB.
fn lisser<const B: usize>(
    img: &[f64],
    valide: &[bool],
    larg: usize,
    haut: usize,
    hs: f64,
    hr: f64,
    fils: usize,
) -> Vec<f32> {
    let n = larg * haut;
    let d = B + 2;
    let xs: Vec<f64> = (0..larg).map(|x| x as f64).collect();
    let mut out = vec![0f32; n * d];
    {
        let lignes: Vec<Mutex<&mut [f32]>> = out.chunks_mut(larg * d).map(Mutex::new).collect();
        let suivante = AtomicUsize::new(0);
        std::thread::scope(|s| {
            for _ in 0..fils.max(1) {
                s.spawn(|| loop {
                    let y = suivante.fetch_add(1, Ordering::Relaxed);
                    if y >= haut {
                        break;
                    }
                    let mut ligne = lignes[y].lock().unwrap();
                    for x in 0..larg {
                        let i = y * larg + x;
                        if !valide[i] {
                            continue;
                        }
                        let mut pos = [x as f64, y as f64];
                        let mut c: [f64; B] = std::array::from_fn(|k| img[k * n + i]);
                        for _ in 0..MAX_ITER {
                            let (dp, dc) =
                                decalage(img, &xs, larg, haut, pos, c, hs, hr);
                            let mut norme = 0.0;
                            for k in 0..2 {
                                pos[k] += dp[k];
                                norme += dp[k] * dp[k];
                            }
                            for k in 0..B {
                                c[k] += dc[k];
                                norme += dc[k] * dc[k];
                            }
                            if norme < SEUIL {
                                break;
                            }
                        }
                        let m = &mut ligne[x * d..(x + 1) * d];
                        m[0] = (pos[0] - x as f64) as f32;
                        m[1] = (pos[1] - y as f64) as f32;
                        for k in 0..B {
                            m[2 + k] = c[k] as f32;
                        }
                    }
                });
            }
        });
    }
    out
}

fn racine(p: &mut [u32], mut i: u32) -> u32 {
    while p[i as usize] != i {
        p[i as usize] = p[p[i as usize] as usize];
        i = p[i as usize];
    }
    i
}

/// Voisins de droite et du bas : chaque couple 4-connexe une seule fois.
fn voisins(i: usize, larg: usize, haut: usize) -> impl Iterator<Item = usize> {
    let (x, y) = (i % larg, i / larg);
    let droite = if x + 1 < larg { Some(i + 1) } else { None };
    let bas = if y + 1 < haut { Some(i + larg) } else { None };
    droite.into_iter().chain(bas)
}

const VIDE: u32 = u32::MAX;

/// Etape 2. Etiquettes 0..nreg dans l'ordre de lecture (`VIDE` = pixel manquant).
fn composantes(
    modes: &[f32],
    valide: &[bool],
    larg: usize,
    haut: usize,
    nb: usize,
    hs: f64,
    hr: f64,
) -> (Vec<u32>, usize) {
    let (n, d) = (larg * haut, nb + 2);
    let dist = |i: usize, j: usize, a: usize, b: usize| {
        (a..b)
            .map(|k| (modes[i * d + k] as f64 - modes[j * d + k] as f64).powi(2))
            .sum::<f64>()
            .sqrt()
    };
    let mut p: Vec<u32> = (0..n as u32).collect();
    for i in 0..n {
        for j in voisins(i, larg, haut) {
            if valide[i] && valide[j] && dist(i, j, 2, d) < hr && dist(i, j, 0, 2) < hs {
                let (a, b) = (racine(&mut p, i as u32), racine(&mut p, j as u32));
                p[a.max(b) as usize] = a.min(b);
            }
        }
    }
    let (mut id, mut lab, mut nreg) = (vec![VIDE; n], vec![VIDE; n], 0u32);
    for i in 0..n {
        if valide[i] {
            let r = racine(&mut p, i as u32) as usize;
            if id[r] == VIDE {
                id[r] = nreg;
                nreg += 1;
            }
            lab[i] = id[r];
        }
    }
    (lab, nreg as usize)
}

/// Etape 3. Dans une passe, tous les voisins sont choisis sur les moyennes du DEBUT de passe ;
/// les fusions et la mise a jour des moyennes viennent apres, comme dans OTB.
fn fusionner(
    img: &[f64],
    lab: &mut [u32],
    nreg: usize,
    larg: usize,
    haut: usize,
    nb: usize,
    minsize: usize,
) {
    let n = larg * haut;
    let mut taille = vec![0usize; nreg];
    let mut somme = vec![0f64; nreg * nb];
    let mut vois: Vec<Vec<u32>> = vec![vec![]; nreg];
    for i in 0..n {
        if lab[i] == VIDE {
            continue;
        }
        let r = lab[i] as usize;
        taille[r] += 1;
        for k in 0..nb {
            somme[r * nb + k] += img[k * n + i];
        }
        for j in voisins(i, larg, haut) {
            if lab[j] != VIDE && lab[j] != lab[i] {
                vois[r].push(lab[j]);
                vois[lab[j] as usize].push(lab[i]);
            }
        }
    }
    let mut p: Vec<u32> = (0..nreg as u32).collect();
    let mut par_taille: BTreeMap<usize, Vec<u32>> = BTreeMap::new();
    for r in 0..nreg {
        par_taille.entry(taille[r]).or_default().push(r as u32);
    }
    while let Some(&t) = par_taille.keys().next() {
        if t >= minsize {
            break;
        }
        let regions = par_taille.remove(&t).unwrap_or_default();
        let mut choix = vec![];
        for &r in &regions {
            let ru = r as usize;
            if p[ru] != r || taille[ru] != t {
                continue;
            }
            let mut v = std::mem::take(&mut vois[ru]);
            for q in v.iter_mut() {
                *q = racine(&mut p, *q);
            }
            v.sort_unstable();
            v.dedup();
            v.retain(|&q| q != r);
            let mut mieux = (f64::MAX, r);
            for &q in &v {
                let qu = q as usize;
                let e: f64 = (0..nb)
                    .map(|k| {
                        (somme[ru * nb + k] / t as f64 - somme[qu * nb + k] / taille[qu] as f64)
                            .powi(2)
                    })
                    .sum();
                if e < mieux.0 {
                    mieux = (e, q);
                }
            }
            vois[ru] = v;
            if mieux.1 != r {
                choix.push((r, mieux.1));
            }
        }
        let mut touchees = vec![];
        for (r, q) in choix {
            let (a, b) = (racine(&mut p, r), racine(&mut p, q));
            if a == b {
                continue;
            }
            let (g, s) = (a.min(b) as usize, a.max(b) as usize);
            p[s] = g as u32;
            taille[g] += taille[s];
            for k in 0..nb {
                somme[g * nb + k] += somme[s * nb + k];
            }
            let v = std::mem::take(&mut vois[s]);
            vois[g].extend(v);
            touchees.push(g as u32);
        }
        touchees.sort_unstable();
        touchees.dedup();
        for g in touchees {
            if p[g as usize] == g {
                par_taille.entry(taille[g as usize]).or_default().push(g);
            }
        }
    }
    for l in lab.iter_mut() {
        if *l != VIDE {
            *l = racine(&mut p, *l);
        }
    }
}

fn renumeroter(lab: &[u32]) -> Vec<i32> {
    let mut id = vec![0i32; lab.len()];
    let mut suivant = 0;
    lab.iter()
        .map(|&l| {
            if l == VIDE {
                return 0;
            }
            if id[l as usize] == 0 {
                suivant += 1;
                id[l as usize] = suivant;
            }
            id[l as usize]
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn deux_plages_nettes() {
        // 12 x 8, moitie gauche a 10, moitie droite a 200
        let img: Vec<f64> = (0..96).map(|i| if i % 12 < 6 { 10.0 } else { 200.0 }).collect();
        let l = segmenter(&img, 12, 8, 1, 3.0, 20.0, 5, 2).unwrap();
        assert!((0..96).all(|i| l[i] == if i % 12 < 6 { 1 } else { 2 }));
    }

    #[test]
    fn petite_region_absorbee_et_pixel_manquant() {
        // un pixel aberrant sur fond uni est fusionne ; un NaN reste a 0
        let mut img = vec![50.0; 64];
        img[27] = 250.0;
        img[0] = f64::NAN;
        let l = segmenter(&img, 8, 8, 1, 2.0, 10.0, 4, 1).unwrap();
        assert_eq!(l[0], 0);
        assert!(l[1..].iter().all(|&v| v == 1));
        assert_eq!(segmenter(&img, 8, 8, 1, 2.0, 10.0, 1, 1).unwrap()[27], 2);
    }

    #[test]
    fn meme_resultat_quel_que_soit_le_nombre_de_fils() {
        let img: Vec<f64> = (0..3 * 900u64).map(|i| ((i * 7919) % 97) as f64).collect();
        let a = segmenter(&img, 30, 30, 3, 4.0, 40.0, 10, 1).unwrap();
        assert_eq!(a, segmenter(&img, 30, 30, 3, 4.0, 40.0, 10, 4).unwrap());
        assert!(segmenter(&img, 30, 10, 9, 4.0, 40.0, 10, 1).is_err());
    }
}
