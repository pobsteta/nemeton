//! Noyau Rust de nemeton (ADR 0003 de nemetonplateforme).
//!
//! Premier contenu : les indices CRswir et CRre de RECONFORT, calcules par
//! pixel. Les formules sont celles d'iota2 (`custom_index.py`, depot amont
//! framagit.org/fl.mouret/reconfort, Apache-2.0), reprises ici sous GPL-3 avec
//! citation de la source.
//!
//! Le paquet R reste utilisable sans ce crate : `R/reconfort_indices.R` porte
//! un repli en R pur qui doit rendre les memes valeurs (test d'egalite a 1e-12).

use extendr_api::prelude::*;

mod fordead;
mod gapfill;
mod indices;
mod meanshift;
mod sharkrf;

pub use indices::{cr_re_pixel, cr_swir_pixel};

/// CRswir par pixel : B11 / (B8A + (1610 - 865) * (B12 - B8A) / (2190 - 865)).
/// Les vecteurs ont la meme longueur ; un NA en entree donne un NA en sortie ;
/// un denominateur nul est remplace par 1.
/// @param b8a Bande B8A (865 nm).
/// @param b11 Bande B11 (1610 nm).
/// @param b12 Bande B12 (2190 nm).
/// @return Vecteur numerique de la longueur des bandes.
/// @noRd
#[extendr]
fn rust_cr_swir(b8a: &[f64], b11: &[f64], b12: &[f64]) -> extendr_api::Result<Vec<f64>> {
    if b8a.len() != b11.len() || b8a.len() != b12.len() {
        return Err(Error::Other(
            "b8a, b11 et b12 doivent avoir la meme longueur".into(),
        ));
    }
    Ok(b8a
        .iter()
        .zip(b11)
        .zip(b12)
        .map(|((&a, &b11), &b12)| {
            if a.is_nan() || b11.is_nan() || b12.is_nan() {
                f64::na()
            } else {
                cr_swir_pixel(a, b11, b12)
            }
        })
        .collect())
}

/// CRre par pixel : B5 / (B4 + (704 - 665) * (B6 - B4) / (741 - 665)).
/// Memes regles que `rust_cr_swir`.
/// @param b4 Bande B4 (665 nm).
/// @param b5 Bande B5 (704 nm).
/// @param b6 Bande B6 (741 nm).
/// @return Vecteur numerique de la longueur des bandes.
/// @noRd
#[extendr]
fn rust_cr_re(b4: &[f64], b5: &[f64], b6: &[f64]) -> extendr_api::Result<Vec<f64>> {
    if b4.len() != b5.len() || b4.len() != b6.len() {
        return Err(Error::Other(
            "b4, b5 et b6 doivent avoir la meme longueur".into(),
        ));
    }
    Ok(b4
        .iter()
        .zip(b5)
        .zip(b6)
        .map(|((&b4, &b5), &b6)| {
            if b4.is_nan() || b5.is_nan() || b6.is_nan() {
                f64::na()
            } else {
                cr_re_pixel(b4, b5, b6)
            }
        })
        .collect())
}

/// Version du crate (preuve que la chaine R <-> Rust fonctionne).
/// @noRd
#[extendr]
fn rust_version() -> String {
    env!("CARGO_PKG_VERSION").to_string()
}

/// Gap-filling lineaire a la regle d'OTB (spec 074 section 4). `valeurs` et
/// `valide` sont en colonnes (n pixels x j dates d'entree triees) ; `mode` :
/// 0 troncature, 1 arrondi floor(x + 0.5), 2 aucune conversion.
/// @noRd
#[extendr]
fn rust_gapfill_lineaire(
    valeurs: &[f64],
    valide: &[i32],
    dates_obs: &[f64],
    dates_sortie: &[f64],
    n: i32,
    mode: i32,
) -> extendr_api::Result<Vec<f64>> {
    let n = n as usize;
    if valeurs.len() != n * dates_obs.len() || valide.len() != valeurs.len() {
        return Err(Error::Other("dimensions incoherentes".into()));
    }
    Ok(gapfill::gapfill_lineaire(valeurs, valide, dates_obs, dates_sortie, n, mode))
}

/// Votes du modele SharkRF (spec 074 etape 4). Memes regles que le repli R.
/// @noRd
#[extendr]
fn rust_sharkrf_votes(
    attr: &[i32],
    seuil: &[f64],
    gauche: &[i32],
    droite: &[i32],
    racines: &[i32],
    x: &[f64],
    n: i32,
    k: i32,
) -> extendr_api::Result<Vec<i32>> {
    let (n, k) = (n as usize, k as usize);
    if attr.len() != seuil.len() || attr.len() != gauche.len() || attr.len() != droite.len() {
        return Err(Error::Other("modele incoherent".into()));
    }
    if n == 0 || x.len() % n != 0 {
        return Err(Error::Other("dimensions de x incoherentes".into()));
    }
    let ncol = (x.len() / n) as i32;
    // Garde : un attribut hors de x ou une classe hors de 0..k ferait paniquer.
    if attr.iter().any(|&a| a >= ncol) || racines.iter().any(|&r| r < 1 || r as usize > attr.len()) {
        return Err(Error::Other("attribut ou racine hors limites".into()));
    }
    if attr.iter().zip(gauche).any(|(&a, &g)| a < 0 && (g < 0 || g as usize >= k)) {
        return Err(Error::Other("classe de feuille hors limites".into()));
    }
    Ok(sharkrf::votes(attr, seuil, gauche, droite, racines, x, n, k))
}

/// Suivi recursif par pixel du moteur FORDEAD natif (spec 075 etape 3). Matrices en ordre colonne
/// (np x ns). Meme resultat que le repli R `.fordead_suivi_r()`.
/// @noRd
#[extendr]
fn rust_fordead_suivi(
    flag: &[i32],
    inv: &[i32],
    stp: &[i32],
    dev: &[f64],
    np: i32,
    ns: i32,
) -> extendr_api::Result<List> {
    let (np, ns) = (np as usize, ns as usize);
    let n = np * ns;
    if flag.len() != n || inv.len() != n || stp.len() != n || dev.len() != n {
        return Err(Error::Other("dimensions incoherentes".into()));
    }
    let r = fordead::suivi(flag, inv, stp, dev, np, ns);
    let [ac, asu, sc, ssu, nn] = r.entiers;
    Ok(list!(
        anomaly_count = ac,
        anomaly_confirmed = asu,
        stop_count = sc,
        stop_confirmed = ssu,
        consecutive_detections = nn,
        anomaly_index = r.indice
    ))
}

/// Etapes 1 et 2 de LSMS sur une tuile (spec 051 sections 9 et 10). `image` : la fenetre lue,
/// une colonne par bande, pixels ligne par ligne. `geo` : fenetre (x0, y0, larg, haut), coeur
/// avec debord (x0, y0, larg, haut), coeur sans debord (larg, haut), image entiere (larg, haut),
/// en pixels comptes depuis 0. `fils` <= 0 : autant de fils que de coeurs. Meme resultat que R.
/// @noRd
#[extendr]
fn rust_lsms_tuile(
    image: &[f64],
    geo: &[i32],
    spatialr: f64,
    ranger: f64,
    fils: i32,
) -> extendr_api::Result<List> {
    if geo.len() != 12 || geo.iter().any(|&v| v < 0) {
        return Err(Error::Other("geometrie de tuile incoherente".into()));
    }
    let g: Vec<usize> = geo.iter().map(|&v| v as usize).collect();
    let rect = |i: usize| meanshift::Rect { x0: g[i], y0: g[i + 1], larg: g[i + 2], haut: g[i + 3] };
    let (fen, coeur) = (rect(0), rect(4));
    let n = fen.larg * fen.haut;
    let dedans = coeur.x0 >= fen.x0
        && coeur.y0 >= fen.y0
        && coeur.x0 + coeur.larg <= fen.x0 + fen.larg
        && coeur.y0 + coeur.haut <= fen.y0 + fen.haut
        && fen.x0 + fen.larg <= g[10]
        && fen.y0 + fen.haut <= g[11];
    if n == 0 || image.is_empty() || image.len() % n != 0 || !dedans {
        return Err(Error::Other("dimensions incoherentes".into()));
    }
    // Ecrit ainsi pour refuser aussi NaN.
    if !(spatialr > 0.0 && ranger > 0.0) {
        return Err(Error::Other("spatialr et ranger doivent etre > 0".into()));
    }
    let fils = if fils > 0 {
        fils as usize
    } else {
        std::thread::available_parallelism().map_or(1, |v| v.get())
    };
    let t = meanshift::tuile(
        image,
        fen,
        coeur,
        (g[8], g[9]),
        (g[10], g[11]),
        image.len() / n,
        spatialr,
        ranger,
        fils,
    )
    .map_err(|e| Error::Other(e.into()))?;
    Ok(list!(
        etiquettes = t.etiquettes,
        taille = t.taille,
        somme = t.somme,
        premier = t.premier,
        paires = t.paires,
        sortie = t.sortie
    ))
}

/// Etape 3 de LSMS : raccord des tuiles et fusion des petites regions, sur la table des regions.
/// @noRd
#[extendr]
fn rust_lsms_assembler(
    taille: &[f64],
    somme: &[f64],
    premier: &[f64],
    paires: &[i32],
    raccords: &[i32],
    minsize: i32,
) -> extendr_api::Result<Vec<i32>> {
    let n = taille.len();
    let hors = |v: &[i32]| v.len() % 2 != 0 || v.iter().any(|&a| a < 1 || a as usize > n);
    if n == 0 || somme.is_empty() || somme.len() % n != 0 || premier.len() != n {
        return Err(Error::Other("dimensions incoherentes".into()));
    }
    if hors(paires) || hors(raccords) || minsize < 0 {
        return Err(Error::Other("region hors limites ou minsize negatif".into()));
    }
    Ok(meanshift::assembler(taille, somme, premier, paires, raccords, minsize as usize))
}

extendr_module! {
    mod nemeton;
    fn rust_gapfill_lineaire;
    fn rust_cr_swir;
    fn rust_cr_re;
    fn rust_sharkrf_votes;
    fn rust_fordead_suivi;
    fn rust_lsms_tuile;
    fn rust_lsms_assembler;
    fn rust_version;
}
