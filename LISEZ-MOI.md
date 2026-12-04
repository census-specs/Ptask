# Ptask v1.6 — package PWA + compte Supabase + rappels + objectifs partagés

## Contenu
```
index.html              l'application
p.html                  page publique d'un objectif partagé (et page de félicitations)
manifest.webmanifest    nom, couleurs, icônes, raccourci « Nouvelle tâche »
sw.js                   service worker : mode hors ligne + mises à jour
vendor/supabase.js      bibliothèque Supabase (embarquée : marche aussi hors ligne)
vendor/qr.js            générateur de QR code
icons/                  icônes (192, 512, maskable, iOS 180, favicon)
splash/                 écrans de lancement iPhone (9 tailles)
```
**Garde ces fichiers ensemble, avec cette arborescence.**

## Mettre en ligne (GitHub Pages, gratuit)
1. Crée un dépôt GitHub (ex. `ptask`), envoie-y **tout** le contenu de ce dossier.
2. Settings → Pages → Branch `main` / dossier `/ (root)` → Save.
3. Ouvre `https://TON-COMPTE.github.io/ptask/`.

L'installation et le hors-ligne exigent **https** : n'ouvre pas `index.html` en double-cliquant dessus.

## Installer
- **iPhone** : ouvre l'adresse dans **Safari** → Partager → « Sur l'écran d'accueil ». Lance l'app depuis l'icône : la barre du bas façon iOS s'active (uniquement dans ce mode).
- **Android / Chrome** : Paramètres de Ptask → « Installer l'application » (ou menu du navigateur).

## Mettre à jour
Remplace les fichiers sur GitHub. Pour forcer la mise à jour du cache hors ligne, change `VERSION` dans `sw.js` (ex. `ptask-v1.4`).

## Aperçu de la barre iOS sur ordinateur
Ajoute `?ios` à l'adresse : `…/index.html?ios`

## Saisie rapide (champ « Ajouter »)
`Appeler Paul demain 14h30 45min !!`
- date : `aujourd'hui`, `demain`, `après-demain`, un jour (`lundi`…)
- heure : `14h`, `14h30`, `à 9h` · durée : `45min`
- priorité : `!` moyenne, `!!` haute

## Bon à savoir
- Sans compte, les données restent **sur l'appareil** (localStorage). Avec un compte, elles sont aussi sauvegardées dans ton projet Supabase. Pense quand même à exporter une sauvegarde de temps en temps (Paramètres) : l'app affiche la date de la dernière.
- Rappels : app ouverte = toujours ; app fermée = après avoir suivi **GUIDE-NOTIFICATIONS.md** (livré à part) puis Paramètres → « Rappels app fermée ».

## Compte et synchronisation (Supabase)
L'URL et la clé publique du projet sont déjà dans `index.html` (constantes `SB_URL` et `SB_KEY`).

**À faire une seule fois**
1. Supabase → SQL Editor : exécuter `ptask-supabase.sql` (fichier livré à part).
2. Settings → API → « Exposed schemas » : ajouter `ptask`.
3. Authentication → URL Configuration → « Redirect URLs » : ajouter l'adresse de Ptask, par ex.
   `https://TON-COMPTE.github.io/ptask/` **et** `https://TON-COMPTE.github.io/ptask/**`.

**Comment ça marche**
- Connexion par e-mail + mot de passe avec confirmation par e-mail : le même compte que ton autre app.
- Sans compte, Ptask fonctionne comme avant (données sur l'appareil).
- Les données restent d'abord sur l'appareil, puis partent vers le cloud : au démarrage, au retour au premier plan, au retour du réseau, 2 secondes après une modification et chaque minute.
- Conflit sur un même élément : le dernier appareil à se synchroniser l'emporte. Une modification ne se perd jamais face à une suppression.
- Nouvelle connexion avec un autre compte sur un appareil : l'app demande de fusionner ou d'effacer l'appareil.
- Le profil (prénom, nom, nom d'utilisateur, téléphone) est rangé sous la clé `ptask` des informations du compte, sans écraser celles de ton autre app.
- Changer de mot de passe (lien « mot de passe oublié ») le change aussi pour ton autre app : c'est le même compte.

## Nouveautés v1.4
- **Journée** (puce à côté de « Aujourd'hui ») : tes tâches sur une grille horaire, heures de travail grisées, trait « maintenant ». Touche un créneau vide pour y créer une tâche. **Planifier** range automatiquement les tâches sans heure (essentielles d'abord, puis priorité) dans les créneaux libres, avec « Annuler ».
- **Minuteur de concentration** : icône ⏱ sur chaque tâche (15/25/45/60 min), pause, +5 min, pause de 5 min à la fin. Le temps s'ajoute à la tâche et au Bilan, qui compare ton estimé et ton réel.
- **Rituel du dimanche** (Bilan → Rituel du dimanche, ou bandeau le dimanche) : ta semaine, les tâches en suspens, équilibrage de la semaine suivante, intention + essentielles du lundi.
- **Habitudes** : heure de rappel dans la fiche ; alerte « ta série est en danger » en fin de journée (série ≥ 3 jours).
- **Base de données** : exécute `ptask-supabase-v2.sql` (après la v1). Tant qu'il n'est pas exécuté, la synchro affiche « Base de données à mettre à jour ».

## Écran des nouveautés et « À propos »
À chaque nouvelle version, un écran « Nouveautés » s'affiche une fois. Pour le prochain : change `APP_VERSION` et ajoute une entrée en tête de `NEWS` dans `index.html`. Paramètres → « À propos » affiche la version et rouvre les nouveautés.

## Objectifs partagés (v1.5)
1. Exécute `ptask-supabase-v3.sql` dans Supabase (après la v1 et la v2). Rien d'autre à régler.
2. Onglet Objectifs → « Nouvel objectif partagé » : nom, nombre de personnes, tâches (une par ligne). Tu es l'administrateur.
3. Invite avec le lien ou le QR code : il ouvre `p.html?s=ton-slug`, la page publique (détails, tâches, qui fait quoi, prénoms seulement). « Rejoindre » ouvre l'app : il faut un compte Ptask.
4. Les membres prennent une tâche libre (ou l'admin l'attribue). « J'ai terminé » envoie la tâche à l'admin, qui valide ou renvoie avec un mot.
5. Quand toutes les tâches sont validées, l'objectif est réalisé : le même lien affiche la page de félicitations (confettis, contributions de chacun). L'app propose de la partager.
Sécurité : les tables ne sont accessibles qu'à travers des fonctions qui vérifient le rôle ; la page publique ne lit que le nom, la description, les tâches et les prénoms.
