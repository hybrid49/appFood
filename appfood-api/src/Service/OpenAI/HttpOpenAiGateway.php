<?php

namespace App\Service\OpenAI;

use App\Exception\ApiProblem;
use App\Service\Video\ExtractedFrame;
use Symfony\Component\Mime\Part\DataPart;
use Symfony\Component\Mime\Part\Multipart\FormDataPart;
use Symfony\Contracts\HttpClient\Exception\TransportExceptionInterface;
use Symfony\Contracts\HttpClient\HttpClientInterface;

final class HttpOpenAiGateway implements OpenAiGateway
{
    public function __construct(
        private readonly HttpClientInterface $httpClient,
        private readonly string $apiKey,
        private readonly int $openAiTimeout,
    ) {
    }

    public function transcribe(string $audioPath, string $model): string
    {
        $form = new FormDataPart([
            'model' => $model,
            'response_format' => 'json',
            'prompt' => 'Transcription culinaire fidèle. Conserve exactement les quantités, unités, durées et températures prononcées, dans la langue parlée. Ne traduis pas et n’ajoute rien.',
            'file' => DataPart::fromPath($audioPath, 'audio.m4a', 'audio/mp4'),
        ]);
        $headers = $form->getPreparedHeaders()->toArray();
        $headers[] = 'Authorization: Bearer '.$this->apiKey;

        $payload = $this->request('POST', 'https://api.openai.com/v1/audio/transcriptions', [
            'headers' => $headers,
            'body' => $form->bodyToIterable(),
        ]);
        $text = trim((string) ($payload['text'] ?? ''));
        if ($text === '') {
            throw new ApiProblem('transcription_failed', 'La transcription audio a échoué.', 502);
        }

        return $text;
    }

    public function describeFrames(array $frames, string $model): array
    {
        $content = [[
            'type' => 'text',
            'text' => 'Décris uniquement ce qui est visible. N’identifie pas un ingrédient si l’image ne permet pas de le reconnaître. Les quantités, températures et temps ne sont rapportés que s’ils sont lisibles. Indique les éléments incertains dans "uncertain".',
        ]];
        foreach ($frames as $frame) {
            if (!$frame instanceof ExtractedFrame || !is_file($frame->path)) {
                continue;
            }
            $raw = file_get_contents($frame->path);
            if ($raw === false) {
                continue;
            }
            $content[] = [
                'type' => 'text',
                'text' => 'Image à '.$frame->timestampSeconds.' secondes.',
            ];
            $content[] = [
                'type' => 'image_url',
                'image_url' => [
                    'url' => 'data:image/jpeg;base64,'.base64_encode($raw),
                    'detail' => 'low',
                ],
            ];
        }
        if (count($content) === 1) {
            return [];
        }

        $payload = $this->chat($model, StructuredSchemas::vision(), [
            ['role' => 'system', 'content' => 'Tu observes une vidéo de recette image par image. Tu ne devines pas.'],
            ['role' => 'user', 'content' => $content],
        ], 'visual_observations');
        $framesOut = $payload['frames'] ?? [];

        return is_array($framesOut) ? array_values(array_filter($framesOut, 'is_array')) : [];
    }

    public function generateRecipe(array $context, string $model): array
    {
        return $this->chat($model, StructuredSchemas::recipe(), [
            [
                'role' => 'system',
                'content' => <<<'PROMPT'
Tu rédiges une recette en français à partir des seules informations fournies.
Règle absolue : n'invente jamais une quantité, une température, un temps de cuisson ou un ingrédient.
Si une information est absente, utilise null et la confiance "unavailable".
"explicit" = dit ou écrit clairement. "observed" = vu sans être annoncé. "inferred" = déduction, réservée au nombre de portions ou à une remarque, jamais à une quantité d'ingrédient.
Ne convertis pas une expression vague ("une poignée", "un peu") en grammes.
Traduis les noms si la source n'est pas en français, sans ajouter d'ingrédient.
PROMPT,
            ],
            ['role' => 'user', 'content' => json_encode($context, JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR)],
        ], 'recipe_draft');
    }

    /**
     * @param list<array<string, mixed>> $messages
     * @param array<string, mixed> $schema
     * @return array<string, mixed>
     */
    private function chat(string $model, array $schema, array $messages, string $name): array
    {
        $payload = $this->request('POST', 'https://api.openai.com/v1/chat/completions', [
            'headers' => [
                'Authorization' => 'Bearer '.$this->apiKey,
                'Content-Type' => 'application/json',
            ],
            'json' => [
                'model' => $model,
                'temperature' => 0.1,
                'response_format' => [
                    'type' => 'json_schema',
                    'json_schema' => [
                        'name' => $name,
                        'strict' => true,
                        'schema' => $schema,
                    ],
                ],
                'messages' => $messages,
            ],
        ]);
        $content = $payload['choices'][0]['message']['content'] ?? null;
        if (!is_string($content) || $content === '') {
            throw new ApiProblem('analysis_failed', 'L’analyse a échoué. Vous pouvez relancer.', 502);
        }
        $decoded = json_decode($content, true);
        if (!is_array($decoded)) {
            throw new ApiProblem('analysis_failed', 'L’analyse a échoué. Vous pouvez relancer.', 502);
        }

        return $decoded;
    }

    /** @return array<string, mixed> */
    private function request(string $method, string $url, array $options): array
    {
        $options['timeout'] = $this->openAiTimeout;
        try {
            $response = $this->httpClient->request($method, $url, $options);
            $status = $response->getStatusCode();
            $body = $response->getContent(false);
        } catch (TransportExceptionInterface $exception) {
            throw new ApiProblem('timeout', 'L’analyse a expiré. Vous pouvez relancer.', 504, $exception);
        }
        if ($status < 200 || $status >= 300) {
            throw new ApiProblem('analysis_failed', 'L’analyse a échoué. Vous pouvez relancer.', 502);
        }
        $decoded = json_decode($body, true);
        if (!is_array($decoded)) {
            throw new ApiProblem('analysis_failed', 'L’analyse a échoué. Vous pouvez relancer.', 502);
        }

        return $decoded;
    }
}
