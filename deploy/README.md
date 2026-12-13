# Installation Unraid

Ce déploiement cible deux conteneurs Sure et Sure-Worker, un PostgreSQL local et un réseau Docker commun. Adapter les chemins et les noms si nécessaire. Les scripts hôte sont installés une fois, après revue. Le service ne télécharge jamais de script à exécuter directement sur l’hôte.

- Conserver les variables sensibles dans sure.env en mode 600. Le script reprend les paramètres applicatifs des conteneurs et leurs montages. Il refuse un changement inattendu des variables.
- Créer paperless/index.json sous le répertoire privé de Sure. Donner la lecture à l’UID de Rails. Un exemple avec des données fictives figure ci-dessous. Le dossier est monté en lecture seule dans le web.
- Installer update.py, candidate.py et verify.rb dans release/ à côté de paperless/. Réserver ce dossier à root. Rendre verify.rb lisible depuis l’image, mode 644.
- Tester avec python3 update.py --check puis exécuter python3 update.py. Programmer cette commande via cron sur l'hôte. Le verrou empêche deux mises à jour simultanées.

~~~json
{"origin":"https://paper.example.org","accounts":{"uuid-exemple":[
  {"document":12,"from":"2024-01-03","to":"2024-02-02","kind":"statement"},
  {"document":13,"from":"2024-02-01","to":"2024-02-15","kind":"export"}
]}}
~~~

Les relevés couvrent les mois dont ils contiennent la majorité des jours. Pour inclure un mois d’ouverture court, ajouter le champ opening_month au format AAAA-MM. Un export est proposé à défaut de relevé mensuel. Limiter sa période à celle que l'on souhaite afficher. Les liens ne sont visibles que du propriétaire du compte. Les droits d'accès au document sont contrôlés par Paperless. Actualiser le fichier local par remplacement atomique après chaque inventaire des relevés. Aucun accès à l’API Paperless depuis Sure.

## Publication et reprise

Toutes les six heures GitHub Actions interroge la dernière version stable publiée par we-promise/sure. La révision de l’image officielle doit correspondre au tag. Les tests de calendrier et de rendu Rails sur PostgreSQL et Redis isolés précèdent la publication du code source dans la branche upstream, dossier source, et du manifeste release.json dans main.

L’hôte exige un workflow réussi pour le commit indiqué, reconstruit l'image avec la même empreinte et contrôle le rendu en lecture seule sur les comptes indexés. Le remplacement des deux conteneurs implique une interruption. Une sauvegarde de la base au format pg_dump est vérifiée par lecture du catalogue avant le démarrage. La vérification finale couvre /up, Sidekiq et les liens Rails. Les anciens conteneurs sont redémarrés en cas d'échec de démarrage. Le tag previous, les modèles précédents et la dernière sauvegarde restent disponibles localement. Les migrations éventuelles ne sont pas annulées automatiquement. En cas de migration incompatible, suspendre cron, conserver la base courante puis examiner la restauration de sure-pre-update.dump avant toute écriture.
