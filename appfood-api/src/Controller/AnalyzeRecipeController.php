<?php

namespace App\Controller;

use App\Exception\ApiProblem;
use App\Service\Recipe\RecipeAnalysisHandler;
use Symfony\Component\HttpFoundation\File\UploadedFile;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\RateLimiter\RateLimiterFactoryInterface;
use Symfony\Component\Routing\Attribute\Route;

final class AnalyzeRecipeController
{
    public function __construct(private readonly RecipeAnalysisHandler $handler)
    {
    }

    #[Route('/api/recipes/analyze', name: 'api_recipes_analyze', methods: ['POST'])]
    public function __invoke(Request $request, RateLimiterFactoryInterface $recipeAnalyzeLimiter): JsonResponse
    {
        $limit = $recipeAnalyzeLimiter->create($request->getClientIp() ?? 'unknown')->consume();
        if (!$limit->isAccepted()) {
            $retry = max(1, $limit->getRetryAfter()->getTimestamp() - time());

            return new JsonResponse([
                'error' => [
                    'code' => 'rate_limited',
                    'message' => 'Trop de demandes. Réessayez plus tard.',
                ],
            ], 429, ['Retry-After' => (string) $retry]);
        }

        $file = $request->files->get('video');
        if (!$file instanceof UploadedFile) {
            throw new ApiProblem('missing_video', 'La vidéo est obligatoire.', 422);
        }

        $description = $this->optionalText($request->request->get('description'), 8000);
        $sourceUrl = $this->url($request->request->get('sourceUrl'));
        $platform = $this->platform($request->request->get('sourcePlatform'));

        return new JsonResponse($this->handler->handle($file, $description, $sourceUrl, $platform));
    }

    private function optionalText(mixed $value, int $max): ?string
    {
        if ($value === null || $value === '') {
            return null;
        }
        if (!is_string($value)) {
            throw new ApiProblem('invalid_request', 'La description est invalide.', 422);
        }
        $text = trim($value);
        if ($text === '') {
            return null;
        }
        if (mb_strlen($text) > $max) {
            throw new ApiProblem('invalid_request', 'La description est trop longue.', 422);
        }

        return $text;
    }

    private function url(mixed $value): ?string
    {
        if ($value === null || $value === '') {
            return null;
        }
        if (!is_string($value) || strlen($value) > 2000) {
            throw new ApiProblem('invalid_request', 'L’adresse de la publication est invalide.', 422);
        }
        $url = trim($value);
        $valid = filter_var($url, FILTER_VALIDATE_URL);
        $scheme = strtolower((string) parse_url($url, PHP_URL_SCHEME));
        if ($valid === false || !in_array($scheme, ['http', 'https'], true)) {
            throw new ApiProblem('invalid_request', 'L’adresse de la publication est invalide.', 422);
        }

        return $url;
    }

    private function platform(mixed $value): string
    {
        if (!is_string($value) || trim($value) === '') {
            return 'instagram';
        }
        $platform = strtolower(trim($value));
        if (!preg_match('/^[a-z0-9_-]{1,32}$/', $platform)) {
            return 'instagram';
        }

        return $platform;
    }
}
