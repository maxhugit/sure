# Courbes des comptes bancaires

Le correctif modifie le composant de la fiche des comptes de dépôt. Pour une vue hebdomadaire ou mensuelle, il lit les soldes de fin de journée de Sure. Dans chaque semaine civile ou mois civil, il garde le premier et le dernier jour, le minimum et le maximum dans leur ordre réel. Si les changements de solde tiennent en huit points, il garde les deux extrémités de chaque palier pour restituer la durée des pics.

Un mouvement annulé dans la même journée peut donc rester invisible. Sur un mois très actif, les variations intermédiaires peuvent être omises. Les vues quotidiennes, les autres types de comptes et les données comptables restent inchangés.

Le déploiement local utilise build.py et peaks.patch après quarterly, flows et finance. Une incompatibilité de contexte arrête la construction avant le remplacement des conteneurs. Pour tester dans une image construite, lancer bin/rails runner - avec regression.rb sur l’entrée standard. Les tests utilisent des soldes fictifs.
