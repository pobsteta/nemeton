# Schéma `deperis-v1` (copie)

Copie **non éditable à la main** de `docs/formats/deperis-v1.schema.json` du dépôt
[pobsteta/ramulus](https://github.com/pobsteta/ramulus), source unique du format d'échange `deperis.gpkg`
(ADR 0003 de Ramulus, § 7 ; mission 061 de nemetonplateforme).

- Copié depuis `origin/main` de Ramulus au commit `a54c0f47ba0b2a79a0af87ae37758f5fae6d47d7` ; dernier commit de
  Ramulus qui touche le schéma ou les cas communs : `da2bd675069a9dbe63808391d9e1310271977d95` (2026-12-02).
- Mise à jour : à chaque version du format, par une session nemeton, **sur brief de Ramulus**. On recopie le fichier
  tel quel, on change l'empreinte ci-dessous et le commit d'origine ; jamais d'édition à la main.
- Le test `tests/testthat/test-deperis.R` recalcule l'empreinte SHA-256 et échoue si elle diffère.
- nemeton lit dans ce schéma, à l'exécution, les 19 essences et leur type, l'abaque et le catalogue des motifs ;
  `importer_deperis()` valide l'instantané du fichier contre ses règles (interpréteur JSON Schema minimal, interne).

| fichier | sha256 |
|---|---|
| `deperis-v1.schema.json` | `7d0511628b4e0e6306ddd845469042940b685241c03a59fd1a4ef480e2ba235b` |
