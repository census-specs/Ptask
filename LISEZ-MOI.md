# Ptask v1.3 — package PWA + compte Supabase

## Contenu
```
index.html              l'application (un seul fichier)
manifest.webmanifest    nom, couleurs, icônes, raccourci « Nouvelle tâche »
sw.js                   service worker : mode hors ligne + mises à jour
vendor/supabase.js      bibliothèque Supabase (embarquée : marche aussi hors ligne)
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
Remplace les fichiers sur GitHub. Pour forcer la mise à jour du cache hors ligne, change `VERSION` dans `sw.js` (ex. `ptask-v1.3`).

## Aperçu de la barre iOS sur ordinateur
Ajoute `?ios` à l'adresse : `…/index.html?ios`

## Saisie rapide (champ « Ajouter »)
`Appeler Paul demain 14h30 45min !!`
- date : `aujourd'hui`, `demain`, `après-demain`, un jour (`lundi`…)
- heure : `14h`, `14h30`, `à 9h` · durée : `45min`
- priorité : `!` moyenne, `!!` haute

## Bon à savoir
- Sans compte, les données restent **sur l'appareil** (localStorage). Avec un compte, elles sont aussi sauvegardées dans ton projet Supabase. Pense quand même à exporter une sauvegarde de temps en temps (Paramètres) : l'app affiche la date de la dernière.
- Les rappels sonnent quand l'app est ouverte ou installée. Rappels app fermée : pas encore disponibles (il faudra un serveur d'envoi de notifications).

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
