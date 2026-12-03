<?php

namespace App\Tests;

use App\Service\Recipe\RecipeNormalizer;
use PHPUnit\Framework\TestCase;

final class RecipeNormalizerTest extends TestCase
{
    public function testStripsInventedQuantitiesAndKeepsTheOriginalLink(): void
    {
        $recipe = (new RecipeNormalizer())->compose(
            model: [
                'title' => 'Pâtes',
                'description' => null,
                'servings' => ['value' => 2, 'confidence' => 'inferred'],
                'preparationTime' => ['minutes' => 10, 'confidence' => 'explicit'],
                'cookingTime' => ['minutes' => 40, 'confidence' => 'inferred'],
                'ingredients' => [
                    [
                        'name' => 'Pâtes',
                        'quantity' => 200,
                        'unit' => 'g',
                        'confidence' => 'explicit',
                        'source' => 'audio',
                        'timestamp' => 3,
                    ],
                    [
                        'name' => 'Crème',
                        'quantity' => 15,
                        'unit' => 'cl',
                        'confidence' => 'inferred',
                        'source' => 'inferred',
                        'timestamp' => null,
                    ],
                ],
                'steps' => [[
                    'description' => 'Cuire.',
                    'duration' => 12,
                    'temperature' => '200 °C',
                    'confidence' => 'inferred',
                    'source' => 'inferred',
                    'timestamp' => 8,
                ]],
                'notes' => [],
                'warnings' => [],
            ],
            description: 'Caption Instagram',
            sourceUrl: 'https://www.instagram.com/reel/ABC123/',
            platform: 'instagram',
            audioAvailable: true,
            videoAnalyzed: true,
            transcriptionAvailable: true,
        );

        self::assertSame(200.0, $recipe['ingredients'][0]['quantity']);
        self::assertSame('explicit', $recipe['ingredients'][0]['confidence']);
        self::assertNull($recipe['ingredients'][1]['quantity']);
        self::assertSame('inferred', $recipe['ingredients'][1]['confidence']);
        self::assertNull($recipe['steps'][0]['duration']);
        self::assertNull($recipe['steps'][0]['temperature']);
        self::assertNull($recipe['cookingTime']['minutes']);
        self::assertSame(10, $recipe['preparationTime']['minutes']);
        self::assertSame(2, $recipe['servings']['value']);
        self::assertSame('https://www.instagram.com/reel/ABC123/', $recipe['source']['url']);
        self::assertSame('Caption Instagram', $recipe['description']);
        self::assertNotEmpty($recipe['analysis']['warnings']);
        self::assertIsNotFloat($recipe['ingredients'][0]['confidence']);
    }

    public function testRejectsUnknownConfidenceLabels(): void
    {
        $recipe = (new RecipeNormalizer())->compose(
            model: [
                'title' => '',
                'ingredients' => [[
                    'name' => 'Sel',
                    'quantity' => 1,
                    'unit' => 'pincée',
                    'confidence' => '0.87',
                    'source' => 'audio',
                ]],
            ],
            description: null,
            sourceUrl: null,
            platform: 'instagram',
            audioAvailable: false,
            videoAnalyzed: false,
            transcriptionAvailable: false,
        );

        self::assertSame('Recette Instagram', $recipe['title']);
        self::assertSame('unavailable', $recipe['ingredients'][0]['confidence']);
        self::assertNull($recipe['ingredients'][0]['quantity']);
    }
}
