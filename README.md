# Sure + Paperless-ngx

Ce dépôt adapte [Sure](https://github.com/we-promise/sure) pour un déploiement sur Unraid. `main` contient les extensions, les tests et les scripts de déploiement. La branche [upstream](https://github.com/maxhugit/sure/tree/upstream/source) conserve le code original de la version stable sous `source/`. Elle sert de référence pour comparer les versions.

## Différences avec Sure d’origine

| Fonction | Comportement ajouté | Code et documentation |
| --- | --- | --- |
| Relevés bancaires | Le calendrier du compte ouvre le relevé du mois dans Paperless-ngx quand une référence est disponible. Les documents restent dans Paperless. | [Extension](extension/) |
| Flux de trésorerie | Sous 640 px de largeur du graphique, les investissements restent regroupés comme les autres catégories. À partir de 640 px, le détail est affiché par défaut. À gauche du bouton d’agrandissement, trois lignes permettent de simplifier la vue et une liste à plusieurs niveaux rétablit le détail. Dans la fenêtre agrandie, la même commande apparaît à gauche de la croix. Les deux vues restent synchronisées sur la page en cours. Le clic conserve le zoom natif de Sure. | [Affichage](extension/cashflow.rb) · [Test](ci/cashflow_test.mjs) |
| Prêts | Les échéances peuvent être trimestrielles. Le rythme mensuel reste le réglage par défaut. Les contrats trimestriels nécessitent une durée en mois divisible par trois. | [Calcul et migration](deploy/quarterly/README.md) |
| Investissements et dépenses | Un administrateur peut choisir une catégorie principale du foyer pour distinguer les investissements des dépenses. Les graphiques et rapports utilisent les mêmes règles et respectent les dates sélectionnées. Pour distinguer capital, intérêts et frais, ventiler les échéances. | [Graphiques](deploy/flows/README.md) · [Règles de calcul](deploy/finance/README.md) |
| Courbes bancaires | Les vues hebdomadaires et mensuelles des comptes de dépôt conservent les soldes extrêmes de fin de journée. Un mouvement annulé le jour même peut rester invisible. | [Échantillonnage](deploy/peaks/README.md) |

## Mise à jour et vérification

1. Le [workflow GitHub Actions](.github/workflows/release.yml) recherche une version stable toutes les six heures. Il peut aussi être lancé manuellement ou lors d’une modification de `main`.
2. Le [script de validation](ci/release.sh) vérifie la provenance de l’image, construit la version candidate et lance les tests de l’extension avant de publier [release.json](release.json). À version source identique, seuls les changements de `Dockerfile`, `extension/` ou `ci/` déclenchent une nouvelle construction.
3. Sur Unraid, [update.py](deploy/update.py) vérifie la validation GitHub et applique les correctifs locaux dans l’ordre `quarterly`, `flows`, `finance`, puis `peaks`. Les fichiers de `deploy/` doivent être synchronisés séparément sur l’hôte. Pour une première installation, consulter les consignes de migration ci-dessus et sauvegarder la base avant toute migration.

Pour contrôler l’affichage après une mise à jour, choisir une période contenant plusieurs investissements. Vérifier le regroupement à 639 px et le détail à 640 px, puis basculer entre les deux vues en plein écran. Le total doit rester identique. Cliquer sur la barre des investissements et revenir à la vue précédente pour vérifier le zoom.

Les données, références documentaires, sauvegardes et secrets restent sur le serveur privé. Ne jamais les publier dans ce dépôt public.
