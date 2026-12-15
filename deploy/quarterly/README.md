# Échéances trimestrielles de Sure

Copier ce dossier quarterly dans release à côté de update.py. Appliquer period.sql une fois sur la base Sure sauvegardée avant de lancer le déploiement. La colonne prend la valeur 1 par défaut. Choisir ensuite la périodicité dans la fiche du prêt. La durée reste exprimée en mois et doit être divisible par trois pour un prêt trimestriel.

Le script update.py applique loans.patch sur une copie des sources de l’image candidate. Un conflit bloque la mise à jour avant le remplacement des conteneurs. Tester la nouvelle image avec bin/rails runner et period_test.rb. Le correctif cible Sure 2026.12.9.

Pour les prêts à échéances constantes en 30/360, la dernière ligne trimestrielle absorbe dans les intérêts un écart inférieur à cent unités monétaires minimales, si le capital est couvert. Les débits réels proviennent du mouvement bancaire parent des virements de capital rapprochés. La vue respecte les droits du compte source et ne crée aucune opération.
