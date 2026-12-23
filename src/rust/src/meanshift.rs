//! Segmentation Large-Scale Mean-Shift (LSMS) d'une image, sans OTB (spec 051 section 9).
//!
//! Portage de l'application `LargeScaleMeanShift` d'Orfeo ToolBox 9.1.1. Algorithme : Michel,
//! Youssefi et Grizonnet (2015), IEEE TGRS 53(2), doi:10.1109/TGRS.2014.2330857.
//!
//! Code d'origine : Copyright (C) 2005-2024 Centre National d'Etudes Spatiales (CNES), licence
//! Apache, version 2.0 (`inst/licenses/OTB-LICENSE`, `inst/licenses/OTB-NOTICE`).
//! MODIFIE par nemeton : reecrit de C++ en Rust, tuilage et raccord propres a nemeton. Ces
//! modifications sont sous GPL-3, comme le reste du paquet.
//!
//! 1. lissage mean-shift, noyau uniforme sur la norme jointe espace + spectre
//!    (`otbMeanShiftSmoothingImageFilter.hxx`, seuil 0,1, 100 iterations, sans mode search) ;
//! 2. composantes 4-connexes des modes proches (`otbLSMSSegmentation.cxx`), avec la MOITIE des
//!    deux rayons : c'est ce que passe `otbLargeScaleMeanShift.cxx` ;
//! 3. fusion des petites regions (`otbLabelImageSmallRegionMergingFilter.hxx`), une passe par
//!    taille croissante, vers le voisin de moyenne la plus proche dans l'image d'ORIGINE.
//!
//! La vectorisation (etape 4 d'OTB) est faite par terra cote R.
//!
//! Tuilage : `tuile()` traite les etapes 1 et 2 sur une fenetre de l'image, `assembler()` raccorde
//! les tuiles et fait l'etape 3 sur la seule table des regions. Le resultat est celui de l'image
//! entiere, car (a) les positions sont calculees en coordonnees de l'image et `sortie` signale un
//! mode parti plus loin que la marge lue (la tuile est alors relue avec une marge plus large) ;
//! (b) chaque tuile deborde d'un pixel a droite et en bas, dont les etiquettes servent au raccord ;
//! (c) les regions sont renumerotees dans l'ordre de lecture de l'image avant la fusion.
//! Le repli en R pur (`R/houppiers_lsms_natif.R`) doit rendre les memes etiquettes.

use std::collections::BTreeMap;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::Mutex;

const SEUIL: f64 = 0.1;
const MAX_ITER: usize = 100;
/// Valeur mise a la place des pixels manquants : trop loin de tout pour peser (poids 0).
const LOIN: f64 = 1e30;
const L: usize = 8;

/// Rectangle de pixels, en coordonnees de l'image entiere.
#[derive(Clone, Copy)]
pub struct Rect {
    pub x0: usize,
    pub y0: usize,
    pub larg: usize,
    pub haut: usize,
}

pub struct Tuile {
    /// Etiquettes 1..n du coeur et de son debord, ligne par ligne ; 0 = pixel manquant.
    pub etiquettes: Vec<i32>,
    /// Par region, sur le coeur SANS le debord : pixels, sommes par bande, premier pixel (rang
    /// dans l'image entiere, infini si la region n'est que dans le debord).
    pub taille: Vec<f64>,
    pub somme: Vec<f64>,
    pub premier: Vec<f64>,
    /// Couples de regions voisines, a la suite.
    pub paires: Vec<i32>,
    /// Vrai si un mode a eu besoin de pixels au-dela de la fenetre lue.
    pub sortie: bool,
}

/// Etapes 1 et 2 sur une tuile. `image` : la fenetre `fen` lue, bandes a la suite, chacune ligne
/// par ligne. `coeur` : les pixels a etiqueter, debord compris ; `propre` : largeur et hauteur du
/// coeur sans le debord. `dim` : dimensions de l'image entiere. `Err` hors de 1 a 8 bandes.
#[allow(clippy::too_many_arguments)]
pub fn tuile(
    image: &[f64],
    fen: Rect,
    coeur: Rect,
    propre: (usize, usize),
    dim: (usize, usize),
    nb: usize,
    spatialr: f64,
    ranger: f64,
    fils: usize,
) -> Result<Tuile, &'static str> {
    let n = fen.larg * fen.haut;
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
    let l = Lissage { img: &img, valide: &valide, fen, coeur, dim, hs: spatialr, hr: ranger, fils };
    let (modes, sortie) = match nb {
        1 => l.lisser::<1>(),
        2 => l.lisser::<2>(),
        3 => l.lisser::<3>(),
        4 => l.lisser::<4>(),
        5 => l.lisser::<5>(),
        6 => l.lisser::<6>(),
        7 => l.lisser::<7>(),
        8 => l.lisser::<8>(),
        _ => return Err("le nombre de bandes doit etre entre 1 et 8"),
    };
    // Rang dans la fenetre lue du pixel i du coeur.
    let rang = |i: usize| {
        (i / coeur.larg + coeur.y0 - fen.y0) * fen.larg + i % coeur.larg + coeur.x0 - fen.x0
    };
    let nc = coeur.larg * coeur.haut;
    let val: Vec<bool> = (0..nc).map(|i| valide[rang(i)]).collect();
    let (lab, nreg) =
        composantes(&modes, &val, coeur.larg, coeur.haut, nb, spatialr * 0.5, ranger * 0.5);
    let mut t = Tuile {
        etiquettes: lab.iter().map(|&l| if l == VIDE { 0 } else { l as i32 + 1 }).collect(),
        taille: vec![0.0; nreg],
        somme: vec![0.0; nreg * nb],
        premier: vec![f64::INFINITY; nreg],
        paires: vec![],
        sortie,
    };
    let mut paires: Vec<(u32, u32)> = vec![];
    for i in 0..nc {
        if lab[i] == VIDE {
            continue;
        }
        let (r, x, y) = (lab[i] as usize, i % coeur.larg, i / coeur.larg);
        if x < propre.0 && y < propre.1 {
            t.taille[r] += 1.0;
            for k in 0..nb {
                t.somme[r * nb + k] += img[k * n + rang(i)];
            }
            let p = (y + coeur.y0) as f64 * dim.0 as f64 + (x + coeur.x0) as f64;
            t.premier[r] = t.premier[r].min(p);
        }
        for j in voisins(i, coeur.larg, coeur.haut) {
            if lab[j] != VIDE && lab[j] != lab[i] {
                paires.push((lab[i].min(lab[j]), lab[i].max(lab[j])));
            }
        }
    }
    paires.sort_unstable();
    paires.dedup();
    t.paires = paires.iter().flat_map(|p| [p.0 as i32 + 1, p.1 as i32 + 1]).collect();
    Ok(t)
}

/// Etape 3 sur toutes les tuiles. Les regions de toutes les tuiles sont numerotees a la suite,
/// 1..n ; `raccords` : couples a reunir (meme pixel vu par deux tuiles) ; `paires` : couples
/// voisins. Rend l'etiquette finale de chaque region, 1..m dans l'ordre de lecture de l'image.
pub fn assembler(
    taille: &[f64],
    somme: &[f64],
    premier: &[f64],
    paires: &[i32],
    raccords: &[i32],
    minsize: usize,
) -> Vec<i32> {
    let n = taille.len();
    if n == 0 {
        return vec![];
    }
    let nb = somme.len() / n;
    let mut p: Vec<u32> = (0..n as u32).collect();
    for c in raccords.chunks_exact(2) {
        let (a, b) = (racine(&mut p, c[0] as u32 - 1), racine(&mut p, c[1] as u32 - 1));
        p[a.max(b) as usize] = a.min(b);
    }
    let rac: Vec<u32> = (0..n as u32).map(|i| racine(&mut p, i)).collect();
    let mut debut = vec![f64::INFINITY; n];
    for i in 0..n {
        let r = rac[i] as usize;
        debut[r] = debut[r].min(premier[i]);
    }
    let mut ordre: Vec<u32> = (0..n as u32).filter(|&i| rac[i as usize] == i).collect();
    ordre.sort_by(|&a, &b| debut[a as usize].total_cmp(&debut[b as usize]));
    let nreg = ordre.len();
    let mut id = vec![0u32; n];
    for (k, &r) in ordre.iter().enumerate() {
        id[r as usize] = k as u32;
    }
    let lab: Vec<u32> = rac.iter().map(|&r| id[r as usize]).collect();
    let (mut t, mut s) = (vec![0usize; nreg], vec![0f64; nreg * nb]);
    for i in 0..n {
        let r = lab[i] as usize;
        t[r] += taille[i] as usize;
        for k in 0..nb {
            s[r * nb + k] += somme[i * nb + k];
        }
    }
    let mut vois: Vec<Vec<u32>> = vec![vec![]; nreg];
    for c in paires.chunks_exact(2) {
        let (a, b) = (lab[c[0] as usize - 1], lab[c[1] as usize - 1]);
        if a != b {
            vois[a as usize].push(b);
            vois[b as usize].push(a);
        }
    }
    let mut p = fusionner(t, s, vois, nb, minsize);
    // La racine est la plus petite etiquette, donc la region vue la premiere.
    let mut fin = vec![0i32; nreg];
    let mut m = 0;
    for r in 0..nreg {
        if p[r] == r as u32 {
            m += 1;
            fin[r] = m;
        }
    }
    lab.iter().map(|&l| fin[racine(&mut p, l) as usize]).collect()
}

/// Vecteur mean-shift au point `p` = (x, y, bandes...) : moyenne des ecarts sur la boule jointe.
#[inline(always)]
#[allow(clippy::needless_range_loop)]
fn decalage<const B: usize>(
    img: &[f64],
    xs: &[f64],
    fen: Rect,
    pos: [f64; 2],
    c: [f64; B],
    hs: f64,
    hr: f64,
) -> ([f64; 2], [f64; B]) {
    let n = fen.larg * fen.haut;
    let (fx, fy) = (fen.x0 as f64, fen.y0 as f64);
    let (is, ir) = (1.0 / (hs * hs), 1.0 / (hr * hr));
    let y0 = (pos[1] - hs).ceil().max(fy) as usize;
    let y1 = (pos[1] + hs).floor().min(fy + fen.haut as f64 - 1.0) as usize;
    let (mut poids, mut sx, mut sy, mut sb) = (0.0, 0.0, 0.0, [0.0; B]);
    for y in y0..=y1 {
        let dy = y as f64 - pos[1];
        let reste = 1.0 - dy * dy * is;
        if reste < 0.0 {
            continue;
        }
        // Marge de 1e-6 : le test exact est `q <= reste`, plus bas.
        let demi = hs * reste.sqrt() + 1e-6;
        let x0 = (pos[0] - demi).ceil().max(fx) as usize;
        let x1 = (pos[0] + demi).floor().min(fx + fen.larg as f64 - 1.0) as usize;
        if x1 < x0 {
            continue;
        }
        let (l, xf) = (x1 - x0 + 1, x0 - fen.x0);
        let o = (y - fen.y0) * fen.larg + xf;
        let xx = &xs[xf..xf + l];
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

struct Lissage<'a> {
    img: &'a [f64],
    valide: &'a [bool],
    fen: Rect,
    coeur: Rect,
    dim: (usize, usize),
    hs: f64,
    hr: f64,
    fils: usize,
}

impl Lissage<'_> {
    /// Vrai si la boule centree en `pos` deborde de la fenetre lue la ou l'image continue.
    fn deborde(&self, pos: [f64; 2]) -> bool {
        let (f, h) = (self.fen, self.hs + 1e-6);
        let bord = |p: f64, o: usize, l: usize, total: usize| {
            (o > 0 && p - h < o as f64) || (o + l < total && p + h > (o + l) as f64 - 1.0)
        };
        bord(pos[0], f.x0, f.larg, self.dim.0) || bord(pos[1], f.y0, f.haut, self.dim.1)
    }

    /// Etape 1. Rend, par pixel du coeur, le deplacement (dx, dy) puis les bandes du mode, en
    /// simple precision comme les images intermediaires d'OTB ; et vrai si la marge a manque.
    fn lisser<const B: usize>(&self) -> (Vec<f32>, bool) {
        let (fen, coeur) = (self.fen, self.coeur);
        let n = fen.larg * fen.haut;
        let d = B + 2;
        let xs: Vec<f64> = (0..fen.larg).map(|x| (x + fen.x0) as f64).collect();
        let mut out = vec![0f32; coeur.larg * coeur.haut * d];
        let sortie = AtomicBool::new(false);
        {
            let lignes: Vec<Mutex<&mut [f32]>> =
                out.chunks_mut(coeur.larg * d).map(Mutex::new).collect();
            let suivante = AtomicUsize::new(0);
            std::thread::scope(|s| {
                for _ in 0..self.fils.max(1) {
                    s.spawn(|| loop {
                        let l = suivante.fetch_add(1, Ordering::Relaxed);
                        if l >= coeur.haut || sortie.load(Ordering::Relaxed) {
                            break;
                        }
                        let mut ligne = lignes[l].lock().unwrap();
                        let y = l + coeur.y0;
                        for x in coeur.x0..coeur.x0 + coeur.larg {
                            let i = (y - fen.y0) * fen.larg + x - fen.x0;
                            if !self.valide[i] {
                                continue;
                            }
                            let mut pos = [x as f64, y as f64];
                            let mut c: [f64; B] = std::array::from_fn(|k| self.img[k * n + i]);
                            for _ in 0..MAX_ITER {
                                if self.deborde(pos) {
                                    sortie.store(true, Ordering::Relaxed);
                                    break;
                                }
                                let (dp, dc) =
                                    decalage(self.img, &xs, fen, pos, c, self.hs, self.hr);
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
                            let m = &mut ligne[(x - coeur.x0) * d..(x - coeur.x0 + 1) * d];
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
        (out, sortie.into_inner())
    }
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
/// Rend le tableau des racines : la racine d'une region est la plus petite etiquette du groupe.
fn fusionner(
    mut taille: Vec<usize>,
    mut somme: Vec<f64>,
    mut vois: Vec<Vec<u32>>,
    nb: usize,
    minsize: usize,
) -> Vec<u32> {
    let nreg = taille.len();
    let mut p: Vec<u32> = (0..nreg as u32).collect();
    let mut par_taille: BTreeMap<usize, Vec<u32>> = BTreeMap::new();
    for (r, &t) in taille.iter().enumerate() {
        par_taille.entry(t).or_default().push(r as u32);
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
    p
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Image entiere par tuiles de cote `cote` et marge `marge` ; (etiquettes, tuiles relues).
    #[allow(clippy::too_many_arguments)]
    fn par_tuiles(
        image: &[f64],
        larg: usize,
        haut: usize,
        nb: usize,
        hs: f64,
        hr: f64,
        minsize: usize,
        fils: usize,
        cote: usize,
        marge: usize,
    ) -> Result<(Vec<i32>, usize), &'static str> {
        let n = larg * haut;
        let (mut taille, mut somme, mut premier) = (vec![], vec![], vec![]);
        let (mut paires, mut raccords) = (vec![], vec![]);
        let (mut lab, mut relues, mut debord) = (vec![0i32; n], 0, vec![]);
        for y0 in (0..haut).step_by(cote) {
            for x0 in (0..larg).step_by(cote) {
                let propre = (cote.min(larg - x0), cote.min(haut - y0));
                let (cl, ch) = ((propre.0 + 1).min(larg - x0), (propre.1 + 1).min(haut - y0));
                let coeur = Rect { x0, y0, larg: cl, haut: ch };
                let mut m = marge;
                let t = loop {
                    let (fx, fy) = (x0.saturating_sub(m), y0.saturating_sub(m));
                    let fen = Rect {
                        x0: fx,
                        y0: fy,
                        larg: (x0 + cl + m).min(larg) - fx,
                        haut: (y0 + ch + m).min(haut) - fy,
                    };
                    let mut v = vec![];
                    for k in 0..nb {
                        for y in fy..fy + fen.haut {
                            let o = k * n + y * larg + fx;
                            v.extend_from_slice(&image[o..o + fen.larg]);
                        }
                    }
                    let t = tuile(&v, fen, coeur, propre, (larg, haut), nb, hs, hr, fils)?;
                    if !t.sortie {
                        break t;
                    }
                    m = m * 2 + 1;
                    relues += 1;
                };
                let base = taille.len() as i32;
                taille.extend(t.taille);
                somme.extend(t.somme);
                premier.extend(t.premier);
                paires.extend(t.paires.iter().map(|p| p + base));
                for i in 0..cl * ch {
                    let (x, y, l) = (i % cl, i / cl, t.etiquettes[i]);
                    if l > 0 {
                        let g = (y + y0) * larg + x + x0;
                        if x < propre.0 && y < propre.1 {
                            lab[g] = l + base;
                        } else {
                            debord.push((g, l + base));
                        }
                    }
                }
            }
        }
        for (g, l) in debord {
            raccords.extend([lab[g], l]);
        }
        let lut = assembler(&taille, &somme, &premier, &paires, &raccords, minsize);
        let lab = lab.iter().map(|&l| if l == 0 { 0 } else { lut[l as usize - 1] }).collect();
        Ok((lab, relues))
    }

    #[allow(clippy::too_many_arguments)]
    fn segmenter(
        image: &[f64],
        larg: usize,
        haut: usize,
        nb: usize,
        hs: f64,
        hr: f64,
        minsize: usize,
        fils: usize,
    ) -> Result<Vec<i32>, &'static str> {
        par_tuiles(image, larg, haut, nb, hs, hr, minsize, fils, larg.max(haut), 0).map(|r| r.0)
    }

    #[test]
    fn les_tuiles_rendent_l_image_entiere() {
        // Plages contrastees et bruitees, avec des trous ; plusieurs decoupages, marges trop courtes comprises.
        let (l, h) = (61usize, 47usize);
        let mut img: Vec<f64> = (0..2 * l * h)
            .map(|i| {
                let (x, y) = (i % l, (i % (l * h)) / l);
                (30 * ((x / 9 + 3 * (y / 8)) % 5) + (i * 7919) % 23) as f64
            })
            .collect();
        for i in [5 * l + 9, 5 * l + 10, 20 * l + 30] {
            img[i] = f64::NAN;
        }
        for (hs, hr, ms) in [(4.0, 25.0, 12), (3.0, 60.0, 1), (5.5, 18.0, 40)] {
            let entier = segmenter(&img, l, h, 2, hs, hr, ms, 2).unwrap();
            let nreg = *entier.iter().max().unwrap();
            assert!(nreg >= 3, "{nreg} regions pour {hs}/{hr}/{ms}");
            let mut relues = 0;
            for (cote, marge) in [(20, 30), (16, 2), (7, 0), (47, 5)] {
                let (t, r) = par_tuiles(&img, l, h, 2, hs, hr, ms, 2, cote, marge).unwrap();
                assert_eq!(entier, t, "cote {cote} marge {marge}");
                relues += r;
            }
            assert!(relues > 0);
        }
    }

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
