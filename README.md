# AppFood — recettes végé / végan

Application Flutter Android pour explorer des recettes végétariennes et végans via l'API [Spoonacular](https://spoonacular.com/food-api), planifier un menu de la semaine, et trouver des recettes à partir des ingrédients de votre frigo.

## Fonctionnalités

- **Recettes** : recherche filtrée végé / végan, détail (ingrédients + étapes)
- **Mon frigo** : saisie d'ingrédients + recettes proches (tolérance aux manquants, slider 0–5)
- **Menu semaine** : planning manuel déjeuner / dîner + liste de courses
- **Favoris** : sauvegarde locale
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
    recipes/      # liste + détail
    fridge/       # recherche par ingrédients
    meal_plan/    # menu semaine + courses
    favorites/
  shared/         # modèles + widgets
```

## Attribution

Powered by [Spoonacular](https://spoonacular.com) (requis par le plan gratuit).
