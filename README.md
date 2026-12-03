# AppFood — recettes végé / végan

Application Flutter **Android** pour explorer des recettes végétariennes et végans via l'API [Spoonacular](https://spoonacular.com/food-api), planifier un menu de la semaine, et trouver des recettes à partir des ingrédients de votre frigo.

## Fonctionnalités

- **Recettes** : recherche filtrée végé / végan, détail (ingrédients + étapes)
- **Mon frigo** : saisie d'ingrédients + recettes proches (tolérance aux manquants, slider 0–5)
- **Menu semaine** : planning manuel déjeuner / dîner + liste de courses
- **Favoris** : sauvegarde locale
- **Recettes personnelles** : création / édition avec photos d'étapes
- **Import Instagram (Android)** : partager un Reel vers AppFood, puis compléter ou analyser la vidéo
- **Cache SQLite** : limite les appels API (détails recettes 7 jours)

## Prérequis

1. [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.8+)
2. Android Studio / SDK Android
3. Une clé API Spoonacular (plan gratuit ~50 points/jour)

## Configuration

```bash
cp .env.example .env
```

Éditez `.env` :

```
SPOONACULAR_API_KEY=votre_cle_ici
```

Obtenez une clé sur : https://spoonacular.com/food-api

## Lancer l'app

```bash
flutter pub get
flutter run
```

## Architecture

```
lib/
  core/           # config, API, SQLite, thème, providers Riverpod
  features/
    recipes/      # liste + détail + éditeur perso
    import/       # réception Android + parseur Instagram + page d'import
    fridge/       # recherche par ingrédients
    meal_plan/    # menu semaine + courses
    favorites/
    library/
    settings/
  shared/         # modèles + widgets
```

## Import de Reels Instagram (V1)

Android uniquement. Depuis Instagram :

**Reel → Partager → AppFood**

AppFood apparaît dans la feuille de partage Android (`text/plain`, `image/*`, `video/*`).

Le contenu réellement transmis par Instagram est récupéré (URL, texte, image et/ou vidéo), puis un brouillon de recette personnelle est ouvert. L'utilisateur complète titre, description, ingrédients et étapes, puis enregistre.

### Limites de cette V1

- Instagram peut ne transmettre **que l'URL**.
- Instagram peut **ne pas transmettre la vidéo**. Ce n'est pas une erreur : l'import continue avec le lien.
- AppFood **ne contourne pas** Instagram : pas de scraping, pas de téléchargement distant du Reel, pas d'API Instagram, pas de login.
- La vidéo n'est copiée que si le partage Android fournit une URI `content://` (ou un fichier) accessible.
- Aucune extraction automatique d'ingrédients.
- Aucune transcription.
- Aucune récupération distante de la caption. Si Instagram l'envoie dans `EXTRA_TEXT`, elle est conservée ; sinon la description reste vide.

Exemple si Instagram n'envoie que l'URL `https://www.instagram.com/reel/ABC123/` :

- Titre : Recette Instagram
- Source : Instagram
- URL : le lien nettoyé
- Image : placeholder de l'app
- Vidéo : « Vidéo non disponible depuis le partage Instagram »
- Description : vide

L'utilisateur peut tout compléter manuellement.

### Analyse facultative

Sur le brouillon, le bouton **Analyser avec l'IA** envoie la vidéo locale au backend `appfood-api/` uniquement lorsque l'utilisateur le demande. Instagram peut ne fournir que le lien : le bouton d'import galerie permet alors de joindre le fichier. Rien n'est enregistré tant que l'utilisateur n'a pas vérifié le résultat.

L'URL du backend se configure dans `.env`, sans clé OpenAI :

```bash
APPFOOD_API_BASE_URL=https://api.exemple.fr
```

Le déploiement du serveur est décrit dans `appfood-api/README.md`.

### Tests ADB (simulation de partage)

Package : `com.appfood.app_food`
Activité : `com.appfood.app_food.MainActivity`

Texte / URL (`ACTION_SEND` `text/plain`) :

```bash
adb shell am start -a android.intent.action.SEND \
  -t text/plain \
  -n com.appfood.app_food/com.appfood.app_food.MainActivity \
  --es android.intent.extra.TEXT "https://www.instagram.com/reel/ABC123/"
```

Texte + phrase :

```bash
adb shell am start -a android.intent.action.SEND \
  -t text/plain \
  -n com.appfood.app_food/com.appfood.app_food.MainActivity \
  --es android.intent.extra.TEXT "Regardez cette recette incroyable ! https://www.instagram.com/reel/ABC123/"
```

Image (`ACTION_SEND` `image/*`) — poussez d'abord un fichier de test :

```bash
adb push /chemin/local/cover.jpg /sdcard/Download/appfood_cover.jpg
adb shell am start -a android.intent.action.SEND \
  -t image/jpeg \
  -n com.appfood.app_food/com.appfood.app_food.MainActivity \
  --es android.intent.extra.TEXT "https://www.instagram.com/reel/ABC123/" \
  --eu android.intent.extra.STREAM file:///sdcard/Download/appfood_cover.jpg
```

Vidéo (`ACTION_SEND` `video/*`) :

```bash
adb push /chemin/local/reel.mp4 /sdcard/Download/appfood_reel.mp4
adb shell am start -a android.intent.action.SEND \
  -t video/mp4 \
  -n com.appfood.app_food/com.appfood.app_food.MainActivity \
  --es android.intent.extra.TEXT "https://www.instagram.com/reel/ABC123/" \
  --eu android.intent.extra.STREAM file:///sdcard/Download/appfood_reel.mp4
```

Les URI `file://` n'ont pas toujours les mêmes grants qu'un vrai partage. Un `file://` peut échouer à la copie (l'URL reste importée). Le cas réel **Partager depuis Instagram** sur un appareil Android reste indispensable :

1. Instagram transmet URL + vidéo → la vidéo est copiée et prévisualisée.
2. Instagram transmet uniquement URL/texte → message « Vidéo non disponible depuis le partage Instagram », l'import continue.

Cas à vérifier aussi : application ouverte, en arrière-plan, et complètement fermée.

## Attribution

Powered by [Spoonacular](https://spoonacular.com) (requis par le plan gratuit).
