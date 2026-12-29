"""Modèle de lecture, le même pour toutes les entrées."""
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression, Ridge
from sklearn.model_selection import GridSearchCV, GroupKFold
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler


def apprendre(cible, X, y, massif):
    """Essence : logistique à classes équilibrées ; hauteur : ridge. Pénalité choisie par massif."""
    if cible == "essence":
        modele = LogisticRegression(class_weight="balanced", max_iter=3000)
        grille = {"logisticregression__C": [0.001, 0.01, 0.1, 1.0]}
        note = "balanced_accuracy"
    else:
        modele = Ridge()
        grille = {"ridge__alpha": [1.0, 10.0, 100.0, 1000.0]}
        note = "neg_root_mean_squared_error"
    tube = make_pipeline(SimpleImputer(strategy="median", keep_empty_features=True), StandardScaler(), modele)
    g = GridSearchCV(tube, grille, scoring=note, cv=GroupKFold(5))
    g.fit(X, y, groups=massif)
    return g.best_estimator_
