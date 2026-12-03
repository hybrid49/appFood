<?php

namespace App\Service\OpenAI;

final class StructuredSchemas
{
    /** @return array<string, mixed> */
    public static function vision(): array
    {
        return [
            'type' => 'object',
            'additionalProperties' => false,
            'required' => ['frames'],
            'properties' => [
                'frames' => [
                    'type' => 'array',
                    'items' => [
                        'type' => 'object',
                        'additionalProperties' => false,
                        'required' => ['timestamp', 'ingredients', 'quantities', 'utensils', 'actions', 'temperatures', 'notes', 'uncertain'],
                        'properties' => [
                            'timestamp' => ['type' => 'integer'],
                            'ingredients' => ['type' => 'array', 'items' => ['type' => 'string']],
                            'quantities' => ['type' => 'array', 'items' => ['type' => 'string']],
                            'utensils' => ['type' => 'array', 'items' => ['type' => 'string']],
                            'actions' => ['type' => 'array', 'items' => ['type' => 'string']],
                            'temperatures' => ['type' => 'array', 'items' => ['type' => 'string']],
                            'notes' => ['type' => 'string'],
                            'uncertain' => ['type' => 'array', 'items' => ['type' => 'string']],
                        ],
                    ],
                ],
            ],
        ];
    }

    /** @return array<string, mixed> */
    public static function recipe(): array
    {
        $confidence = ['type' => 'string', 'enum' => ['explicit', 'observed', 'inferred', 'unavailable']];
        $source = ['type' => 'string', 'enum' => ['description', 'audio', 'video', 'inferred']];

        return [
            'type' => 'object',
            'additionalProperties' => false,
            'required' => ['title', 'description', 'servings', 'preparationTime', 'cookingTime', 'ingredients', 'steps', 'notes', 'warnings'],
            'properties' => [
                'title' => ['type' => 'string'],
                'description' => ['type' => ['string', 'null']],
                'servings' => [
                    'type' => 'object',
                    'additionalProperties' => false,
                    'required' => ['value', 'confidence'],
                    'properties' => [
                        'value' => ['type' => ['integer', 'null']],
                        'confidence' => $confidence,
                    ],
                ],
                'preparationTime' => self::time($confidence),
                'cookingTime' => self::time($confidence),
                'ingredients' => [
                    'type' => 'array',
                    'items' => [
                        'type' => 'object',
                        'additionalProperties' => false,
                        'required' => ['name', 'quantity', 'unit', 'confidence', 'source', 'timestamp'],
                        'properties' => [
                            'name' => ['type' => 'string'],
                            'quantity' => ['type' => ['number', 'null']],
                            'unit' => ['type' => ['string', 'null']],
                            'confidence' => $confidence,
                            'source' => $source,
                            'timestamp' => ['type' => ['integer', 'null']],
                        ],
                    ],
                ],
                'steps' => [
                    'type' => 'array',
                    'items' => [
                        'type' => 'object',
                        'additionalProperties' => false,
                        'required' => ['order', 'description', 'duration', 'temperature', 'confidence', 'source', 'timestamp'],
                        'properties' => [
                            'order' => ['type' => 'integer'],
                            'description' => ['type' => 'string'],
                            'duration' => ['type' => ['integer', 'null']],
                            'temperature' => ['type' => ['string', 'null']],
                            'confidence' => $confidence,
                            'source' => $source,
                            'timestamp' => ['type' => ['integer', 'null']],
                        ],
                    ],
                ],
                'notes' => ['type' => 'array', 'items' => ['type' => 'string']],
                'warnings' => ['type' => 'array', 'items' => ['type' => 'string']],
            ],
        ];
    }

    /** @param array<string, mixed> $confidence */
    private static function time(array $confidence): array
    {
        return [
            'type' => 'object',
            'additionalProperties' => false,
            'required' => ['minutes', 'confidence'],
            'properties' => [
                'minutes' => ['type' => ['integer', 'null']],
                'confidence' => $confidence,
            ],
        ];
    }
}
