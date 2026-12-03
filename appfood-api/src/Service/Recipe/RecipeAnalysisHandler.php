<?php

namespace App\Service\Recipe;

use App\Exception\ApiProblem;
use App\Service\OpenAI\OpenAiGateway;
use App\Service\Video\TempWorkspace;
use App\Service\Video\UploadedVideoGuard;
use App\Service\Video\VideoProcessor;
use Psr\Log\LoggerInterface;
use Symfony\Component\HttpFoundation\File\UploadedFile;

final class RecipeAnalysisHandler
{
    public function __construct(
        private readonly UploadedVideoGuard $guard,
        private readonly VideoProcessor $videos,
        private readonly OpenAiGateway $openai,
        private readonly RecipeNormalizer $normalizer,
        private readonly LoggerInterface $logger,
        private readonly string $transcriptionModel,
        private readonly string $visionModel,
        private readonly string $recipeModel,
        private readonly int $maxDurationSeconds,
    ) {
    }

    /** @return array<string, mixed> */
    public function handle(
        UploadedFile $video,
        ?string $description,
        ?string $sourceUrl,
        string $platform,
    ): array {
        $workspace = new TempWorkspace();
        $started = hrtime(true);
        try {
            $stored = $this->guard->store($video, $workspace);
            $this->logger->info('recipe_analysis_started', [
                'bytes' => filesize($stored) ?: 0,
                'platform' => $platform,
            ]);
            $probe = $this->videos->probe($stored);
            if ($probe->durationSeconds > $this->maxDurationSeconds) {
                throw new ApiProblem('video_too_long', 'La vidéo dépasse la durée maximale autorisée.', 422);
            }

            $audio = $this->videos->extractAudio($stored, $workspace->directory, $probe);
            $frames = $this->videos->extractFrames($stored, $workspace->directory, $probe);

            $transcript = null;
            if ($audio !== null) {
                $transcript = $this->openai->transcribe($audio->path, $this->transcriptionModel);
            }
            $visual = $frames === [] ? [] : $this->openai->describeFrames($frames, $this->visionModel);

            $usable = ($transcript !== null && trim($transcript) !== '')
                || $visual !== []
                || ($description !== null && trim($description) !== '');

            $model = null;
            $warnings = [];
            if (!$usable) {
                $warnings[] = 'Aucune information exploitable n’a été trouvée dans la vidéo.';
            } else {
                $model = $this->openai->generateRecipe([
                    'description' => $description,
                    'transcript' => $transcript,
                    'visualObservations' => $visual,
                ], $this->recipeModel);
            }

            $recipe = $this->normalizer->compose(
                model: $model,
                description: $description,
                sourceUrl: $sourceUrl,
                platform: $platform,
                audioAvailable: $probe->hasAudio,
                videoAnalyzed: $frames !== [],
                transcriptionAvailable: $transcript !== null && trim($transcript) !== '',
                extraWarnings: $warnings,
            );
            $this->logger->info('recipe_analysis_finished', [
                'duration_ms' => (int) ((hrtime(true) - $started) / 1_000_000),
                'audio' => $probe->hasAudio,
                'frames' => count($frames),
            ]);

            return $recipe;
        } finally {
            $workspace->cleanup();
        }
    }
}
