<?php

namespace App\Service\Recipe;

final class RecipeNormalizer
{
    private const CONFIDENCE = ['explicit', 'observed', 'inferred', 'unavailable'];
    private const SOURCE = ['description', 'audio', 'video', 'inferred'];

    /**
     * @param array<string, mixed>|null $model
     * @param list<string> $extraWarnings
     * @return array<string, mixed>
     */
    public function compose(
        ?array $model,
        ?string $description,
        ?string $sourceUrl,
        string $platform,
        bool $audioAvailable,
        bool $videoAnalyzed,
        bool $transcriptionAvailable,
        array $extraWarnings = [],
    ): array {
        $model ??= [];
        $warnings = $extraWarnings;
        foreach ($model['warnings'] ?? [] as $warning) {
            if (is_string($warning) && trim($warning) !== '') {
                $warnings[] = trim($warning);
            }
        }

        $ingredients = [];
        foreach (array_slice((array) ($model['ingredients'] ?? []), 0, 40) as $raw) {
            if (!is_array($raw)) {
                continue;
            }
            $name = $this->text($raw['name'] ?? null, 120);
            if ($name === null) {
                continue;
            }
            $confidence = $this->confidence($raw['confidence'] ?? null);
            $quantity = $this->quantity($raw['quantity'] ?? null);
            if (!in_array($confidence, ['explicit', 'observed'], true)) {
                if ($quantity !== null) {
                    $warnings[] = 'Une quantité non confirmée a été retirée.';
                }
                $quantity = null;
            }
            $ingredients[] = [
                'name' => $name,
                'quantity' => $quantity,
                'unit' => $quantity === null ? null : $this->text($raw['unit'] ?? null, 24),
                'confidence' => $confidence,
                'source' => $this->source($raw['source'] ?? null),
                'timestamp' => $this->timestamp($raw['timestamp'] ?? null),
            ];
        }

        $steps = [];
        $order = 1;
        foreach (array_slice((array) ($model['steps'] ?? []), 0, 30) as $raw) {
            if (!is_array($raw)) {
                continue;
            }
            $text = $this->text($raw['description'] ?? null, 1000);
            if ($text === null) {
                continue;
            }
            $confidence = $this->confidence($raw['confidence'] ?? null);
            $duration = $this->minutes($raw['duration'] ?? null);
            $temperature = $this->text($raw['temperature'] ?? null, 40);
            if (!in_array($confidence, ['explicit', 'observed'], true)) {
                if ($duration !== null || $temperature !== null) {
                    $warnings[] = 'Un temps ou une température non confirmé a été retiré.';
                }
                $duration = null;
                $temperature = null;
            }
            $steps[] = [
                'order' => $order,
                'description' => $text,
                'duration' => $duration,
                'temperature' => $temperature,
                'confidence' => $confidence,
                'source' => $this->source($raw['source'] ?? null),
                'timestamp' => $this->timestamp($raw['timestamp'] ?? null),
            ];
            ++$order;
        }

        $title = $this->text($model['title'] ?? null, 140) ?? 'Recette Instagram';
        $generatedDescription = $this->text($model['description'] ?? null, 4000);
        $warnings = array_values(array_unique($warnings));

        return [
            'title' => $title,
            'description' => $generatedDescription ?? $this->text($description, 4000),
            'servings' => [
                'value' => $this->minutes($model['servings']['value'] ?? null),
                'confidence' => $this->confidence($model['servings']['confidence'] ?? null),
            ],
            'preparationTime' => $this->time($model['preparationTime'] ?? null),
            'cookingTime' => $this->time($model['cookingTime'] ?? null),
            'ingredients' => $ingredients,
            'steps' => $steps,
            'notes' => $this->notes($model['notes'] ?? []),
            'source' => [
                'platform' => $platform,
                'url' => $sourceUrl,
            ],
            'analysis' => [
                'audioAvailable' => $audioAvailable,
                'videoAnalyzed' => $videoAnalyzed,
                'transcriptionAvailable' => $transcriptionAvailable,
                'warnings' => $warnings,
            ],
        ];
    }

    /** @param mixed $value */
    private function time(mixed $value): array
    {
        if (!is_array($value)) {
            return ['minutes' => null, 'confidence' => 'unavailable'];
        }
        $confidence = $this->confidence($value['confidence'] ?? null);
        $minutes = $this->minutes($value['minutes'] ?? null);
        if (!in_array($confidence, ['explicit', 'observed'], true)) {
            $minutes = null;
        }

        return ['minutes' => $minutes, 'confidence' => $confidence];
    }

    /** @param mixed $value */
    private function quantity(mixed $value): ?float
    {
        if (!is_int($value) && !is_float($value)) {
            return null;
        }
        if ($value < 0) {
            return null;
        }

        return (float) $value;
    }

    /** @param mixed $value */
    private function minutes(mixed $value): ?int
    {
        if (!is_int($value) && !is_float($value)) {
            return null;
        }
        $minutes = (int) $value;
        if ($minutes < 0 || $minutes > 24 * 60) {
            return null;
        }

        return $minutes;
    }

    /** @param mixed $value */
    private function timestamp(mixed $value): ?int
    {
        if (!is_int($value) && !is_float($value)) {
            return null;
        }
        $timestamp = (int) $value;

        return $timestamp >= 0 ? $timestamp : null;
    }

    /** @param mixed $value */
    private function text(mixed $value, int $max): ?string
    {
        if (!is_string($value)) {
            return null;
        }
        $text = trim($value);
        if ($text === '') {
            return null;
        }

        return mb_substr($text, 0, $max);
    }

    /** @param mixed $value */
    private function confidence(mixed $value): string
    {
        return is_string($value) && in_array($value, self::CONFIDENCE, true) ? $value : 'unavailable';
    }

    /** @param mixed $value */
    private function source(mixed $value): string
    {
        return is_string($value) && in_array($value, self::SOURCE, true) ? $value : 'inferred';
    }

    /** @return list<string> */
    private function notes(mixed $value): array
    {
        if (!is_array($value)) {
            return [];
        }
        $notes = [];
        foreach (array_slice($value, 0, 20) as $note) {
            $text = $this->text($note, 400);
            if ($text !== null) {
                $notes[] = $text;
            }
        }

        return $notes;
    }
}
