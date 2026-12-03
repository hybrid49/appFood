<?php

namespace App\Tests\Double;

use App\Service\OpenAI\OpenAiGateway;

final class FakeOpenAiGateway implements OpenAiGateway
{
    public int $transcriptions = 0;
    public int $visions = 0;
    public int $recipes = 0;

    public function transcribe(string $audioPath, string $model): string
    {
        ++$this->transcriptions;

        return '200 grammes de pâtes, dix minutes.';
    }

    public function describeFrames(array $frames, string $model): array
    {
        ++$this->visions;

        return [[
            'timestamp' => 4,
            'ingredients' => ['champignons'],
            'quantities' => [],
            'utensils' => ['poêle'],
            'actions' => ['faire revenir'],
            'temperatures' => [],
            'notes' => '',
            'uncertain' => ['champignons'],
        ]];
    }

    public function generateRecipe(array $context, string $model): array
    {
        ++$this->recipes;

        return [
            'title' => 'Pâtes aux champignons',
            'description' => 'Recette observée.',
            'servings' => ['value' => 2, 'confidence' => 'inferred'],
            'preparationTime' => ['minutes' => 10, 'confidence' => 'explicit'],
            'cookingTime' => ['minutes' => null, 'confidence' => 'unavailable'],
            'ingredients' => [[
                'name' => 'Pâtes',
                'quantity' => 200,
                'unit' => 'g',
                'confidence' => 'explicit',
                'source' => 'audio',
                'timestamp' => 2,
            ]],
            'steps' => [[
                'order' => 1,
                'description' => 'Cuire les pâtes.',
                'duration' => 10,
                'temperature' => null,
                'confidence' => 'explicit',
                'source' => 'audio',
                'timestamp' => 2,
            ]],
            'notes' => [],
            'warnings' => [],
        ];
    }
}
