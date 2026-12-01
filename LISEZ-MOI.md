# Ptask v1.2 — package PWA

## Contenu
```
index.html              l'application (un seul fichier)
manifest.webmanifest    nom, couleurs, icônes, raccourci « Nouvelle tâche »
sw.js                   service worker : mode hors ligne + mises à jour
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
- Les données restent **sur l'appareil** (localStorage). Pense à exporter une sauvegarde de temps en temps (Paramètres) : l'app affiche la date de la dernière.
- Les rappels sonnent quand l'app est ouverte ou installée. Rappels app fermée : prévus avec Supabase.
- Le compte reste local pour l'instant (aucune modification, prêt pour Supabase).
