# Ptask

**Tâches, habitudes, objectifs et bilans, dans une seule app qui s'installe sur le téléphone.**
Ptask est une PWA en JavaScript pur (un seul `index.html`, aucune étape de build), conçue en Material 3, utilisable hors ligne et synchronisée via Supabase.

![Page publique d'un objectif partagé](docs/page-publique.png)

## Fonctionnalités

- **Tâches** : sous-tâches, échéances, durées, priorités, recherche.
- **Journée** : frise horaire, planification, minuteur de concentration.
- **Habitudes** : séries, rappels à heure fixe.
- **Objectifs** : suivi personnel, bilan du soir, rituel du dimanche.
- **Objectifs partagés** : un administrateur crée l'objectif, fixe le nombre de personnes et les tâches. Chacun rejoint par lien ou QR code, marque ses tâches comme faites, l'administrateur valide. À la fin, une page de félicitations publique est partagée.
- **Notifications push** (Web Push) pour les rappels et la fin des sessions de concentration.
- **Hors ligne d'abord** : tout fonctionne sans réseau, la synchronisation se fait ensuite.
- **Tout est relié** : tes tâches partagées apparaissent dans les listes, et un objectif (personnel ou partagé) ouvre ses tâches pour les terminer ou les valider.
- **Écrans animés (v1.12)** : « Ma journée » (tâches qui apparaissent une à une, ajout rapide, « Se lancer »), bilan du soir en pages schématisées avec emoji du jour, rituel du dimanche en plein écran, chaque page avec sa propre transition.
- **Moments réservés** : le bilan du soir (dès 18 h) et le rituel du dimanche restent grisés, avec un message, tant que ce n'est pas le moment.
- Mode clair et sombre, écran « Nouveautés » à chaque mise à jour.

## Installation

### 1. Héberger l'app (GitHub Pages)

1. Place le contenu de ce dépôt à la racine (`index.html`, `p.html`, `sw.js`, `manifest.webmanifest`, `icons/`, `splash/`, `vendor/`).
2. Settings → Pages → Deploy from a branch → `main` / racine.
3. Ouvre l'adresse sur ton téléphone puis « Ajouter à l'écran d'accueil ».

### 2. Préparer Supabase

Dans le SQL Editor de ton projet, exécute **dans cet ordre** (les scripts sont rejouables) :

| Ordre | Fichier | Apporte |
|---|---|---|
| 1 | `supabase/1-ptask-supabase.sql` | tables et sécurité de base (schéma `ptask`) |
| 2 | `supabase/2-ptask-supabase-v2.sql` | concentration, rappels, tables push |
| 3 | `supabase/3-ptask-supabase-v3.sql` | objectifs partagés et page publique |

Ensuite : Settings → API → **Exposed schemas** → ajoute `ptask`.
L'URL du projet et la clé publique (`publishable`) se renseignent en haut du script de `index.html`. Cette clé est faite pour être publique ; la sécurité repose sur les règles RLS et les fonctions `security definer`.

### 3. Notifications (facultatif)

Suis `supabase/GUIDE-NOTIFICATIONS.md` : clés VAPID, fonction Edge `supabase/functions/ptask-push`, appel chaque minute via pg_cron.

> Ne publie jamais les clés VAPID privées, la clé `service_role` ni le secret du cron.

## Objectifs partagés : sécurité

- Les tables sont fermées par RLS **sans aucune règle** : tout passe par des fonctions `sg_*` qui vérifient l'identité et le rôle.
- La page publique (`p.html?s=slug`) n'appelle que `sg_public`, qui ne renvoie que le nom de l'objectif, les tâches et les **prénoms**. Pas d'e-mail.
- Rejoindre exige un compte Ptask.

## Structure

```
index.html            l'application
p.html                page publique d'un objectif partagé
sw.js                 service worker (cache hors ligne, push)
manifest.webmanifest  manifeste PWA
icons/ splash/        icônes et écrans de lancement iOS
vendor/               supabase-js et générateur de QR code (embarqués)
supabase/             scripts SQL, fonction Edge, guide notifications
docs/                 captures d'écran
```

## Mettre à jour

Remplace les fichiers sur GitHub. Le numéro de version est dans `index.html` (`APP_VERSION`) et dans `sw.js` (`VERSION`) : change les deux pour forcer la mise à jour du cache. L'app affiche alors l'écran « Nouveautés ».

## Prochaines pistes

Gestes de balayage, doublons et modèles de tâches, liens cliquables, saisie vocale, habitudes « N fois par semaine », synchronisation en temps réel, verrouillage par code ou Face ID.

## Licence

À choisir (par exemple MIT) avant de rendre le dépôt public.
