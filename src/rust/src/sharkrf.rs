//! Prediction du modele SharkRF (RECONFORT v3) : un vote par arbre.
//!
//! Le modele est celui lu par `reconfort_sharkrf_lire()` (representation
//! compacte, index globaux 1-based) ; il n'y a pas de second lecteur. Regle de
//! descente identique au repli R : `x[attribut] <= seuil` va a gauche, sinon a
//! droite ; une feuille (`attr < 0`) porte sa classe 0-based dans `gauche`.

/// Votes par classe. `x` est en colonnes (n pixels x `ncol` variables) ; les
/// lignes sans NA sont garanties par l'appelant. Sortie en colonnes (n x k).
pub fn votes(
    attr: &[i32],
    seuil: &[f64],
    gauche: &[i32],
    droite: &[i32],
    racines: &[i32],
    x: &[f64],
    n: usize,
    k: usize,
) -> Vec<i32> {
    let ncol = x.len() / n.max(1);
    let mut sortie = vec![0i32; n * k];
    // Sous-blocs de pixels recopies ligne par ligne (les 134 variables d'un pixel
    // contigues), arbre en boucle externe : un sous-bloc (~0,5 Mo) et les noeuds
    // d'un arbre (quelques milliers) tiennent en cache pendant la descente.
    const SB: usize = 512;
    let mut xt = vec![0f64; SB * ncol];
    let mut debut = 0;
    while debut < n {
        let m = SB.min(n - debut);
        for j in 0..ncol {
            for p in 0..m {
                xt[p * ncol + j] = x[j * n + debut + p];
            }
        }
        for &r in racines {
            for p in 0..m {
                let ligne = &xt[p * ncol..(p + 1) * ncol];
                let mut nd = (r - 1) as usize;
                loop {
                    let a = attr[nd];
                    if a < 0 {
                        sortie[(gauche[nd] as usize) * n + debut + p] += 1;
                        break;
                    }
                    nd = if ligne[a as usize] <= seuil[nd] {
                        (gauche[nd] - 1) as usize
                    } else {
                        (droite[nd] - 1) as usize
                    };
                }
            }
        }
        debut += m;
    }
    sortie
}

#[cfg(test)]
mod tests {
    use super::*;

    // Arbre a un noeud : x[0] <= 0.5 -> feuille classe 0, sinon feuille classe 1.
    // Noeuds 1-based : 1 = test, 2 = feuille 0, 3 = feuille 1 (attr < 0, classe dans `gauche`).
    #[test]
    fn un_arbre_deux_feuilles() {
        let attr = [0, -1, -1];
        let seuil = [0.5, 0.0, 0.0];
        let gauche = [2, 0, 1];
        let droite = [3, 0, 0];
        // deux pixels (x en colonnes, ncol = 1) : 0.2 et 0.9
        let v = votes(&attr, &seuil, &gauche, &droite, &[1], &[0.2, 0.9], 2, 2);
        // sortie en colonnes (n x k) : classe 0 -> [1, 0], classe 1 -> [0, 1]
        assert_eq!(v, vec![1, 0, 0, 1]);
    }

    #[test]
    fn egalite_au_seuil_va_a_gauche() {
        let attr = [0, -1, -1];
        let seuil = [0.5, 0.0, 0.0];
        let gauche = [2, 0, 1];
        let droite = [3, 0, 0];
        let v = votes(&attr, &seuil, &gauche, &droite, &[1, 1], &[0.5], 1, 2);
        assert_eq!(v, vec![2, 0]);
    }
}
