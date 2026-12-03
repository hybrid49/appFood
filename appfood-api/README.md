# AppFood API

Backend stateless qui transforme une vidéo de recette en brouillon structuré. La clé OpenAI reste sur ce serveur. Les recettes sont enregistrées dans l'application Android, pas ici.

## Prérequis

- Docker et Docker Compose
- Une clé API OpenAI
- Un reverse proxy HTTPS déjà présent sur le VPS

## Configuration

```bash
cd appfood-api
cp .env.example .env
```

Renseignez au minimum :

```bash
APP_SECRET=une_chaine_longue_et_aleatoire
OPENAI_API_KEY=sk-...
```

Ne commitez jamais `.env`.

| Variable | Rôle |
| --- | --- |
| `OPENAI_API_KEY` | Clé OpenAI, uniquement côté serveur |
| `OPENAI_TRANSCRIPTION_MODEL` | Transcription, par défaut `gpt-4o-mini-transcribe` |
| `OPENAI_VISION_MODEL` | Lecture des images, par défaut `gpt-4o-mini` |
| `OPENAI_RECIPE_MODEL` | Rédaction de la recette, par défaut `gpt-4o-mini` |
| `OPENAI_TIMEOUT` | Timeout HTTP vers OpenAI, en secondes |
| `MAX_VIDEO_SIZE` | Taille max en octets (défaut 100 Mo) |
| `MAX_VIDEO_DURATION` | Durée max en secondes (défaut 180) |
| `MAX_EXTRACTED_FRAMES` | Nombre max d'images envoyées (défaut 8) |
| `FRAME_INTERVAL_SECONDS` | Intervalle de base entre deux images (défaut 2) |
| `TRUSTED_PROXIES` | IP du reverse proxy, ou `REMOTE_ADDR` |
| `CORS_ALLOW_ORIGIN` | Laisser vide pour l'application mobile |

`upload_max_filesize`, `post_max_size` et `client_max_body_size` sont à 120 Mo dans l'image. Si vous augmentez `MAX_VIDEO_SIZE`, augmentez aussi ces trois limites.

## Lancer en local

```bash
docker compose up --build -d
curl http://127.0.0.1:8096/api/health
```

Le conteneur écoute en interne sur le port 8080. Sur la machine, il est publié sur le port **8096**, parce que le port 8080 est déjà pris.

## Endpoint

`POST /api/recipes/analyze`

`multipart/form-data` :

- `video` : fichier obligatoire (`mp4`, `webm`, `mov`, `mkv`, `3gp`)
- `description` : texte facultatif
- `sourceUrl` : URL http(s) facultative
- `sourcePlatform` : facultatif, `instagram` par défaut

La vidéo, l'audio et les images sont supprimés à la fin du traitement, y compris en cas d'erreur. Aucun appel OpenAI n'est fait par les tests automatiques.

Limite : 6 analyses par 10 minutes et par adresse IP. Derrière un proxy, réglez `TRUSTED_PROXIES` pour que cette limite voie l'IP du client. Sans cela, seule l'IP du proxy est comptée, ce qui limite tout le monde ensemble.

## Déploiement sur un VPS

Le conteneur est indépendant de l'application Flutter.

```bash
git clone <dépôt> appFood
cd appFood/appfood-api
cp .env.example .env
# éditer .env
docker compose up --build -d
```

Placez un reverse proxy HTTPS devant le port **8096**. Un exemple Nginx est dans `deploy/vps-nginx.conf`. Avec le Caddy déjà en place, ajoutez un bloc vers `127.0.0.1:8096`.

Dans `.env` du serveur :

```bash
APP_ENV=prod
APP_DEBUG=0
TRUSTED_PROXIES=REMOTE_ADDR
```

`REMOTE_ADDR` convient quand le seul client du conteneur est le reverse proxy de la même machine.

Vérifiez :

```bash
curl -fsS https://api.exemple.fr/api/health
```

Dans l'application Flutter, `.env` contient uniquement l'URL, jamais la clé OpenAI :

```bash
APPFOOD_API_BASE_URL=https://api.exemple.fr
```

Un émulateur Android joint la machine hôte avec `http://10.0.2.2:8096`. Le trafic HTTP clair est autorisé seulement dans le manifeste de debug. Une version release doit utiliser HTTPS.

## Tests

```bash
composer install
vendor/bin/phpunit
```

Les tests FFmpeg sont ignorés si `ffmpeg` n'est pas installé. Aucune requête n'est envoyée à OpenAI.

## Limites

- Une seule requête HTTP couvre transcription, images et rédaction. L'application affiche ces étapes, sans pourcentage inventé.
- Huit images au maximum, une toutes les 2 secondes ou davantage si la vidéo est longue.
- Les quantités, temps et températures qui ne sont pas explicites ou lus à l'image sont retirés.
- Pas de file d'attente, pas de base de données, pas de conservation des vidéos.
