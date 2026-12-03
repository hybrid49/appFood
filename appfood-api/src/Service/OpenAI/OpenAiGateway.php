<?php

namespace App\Service\OpenAI;

use App\Service\Video\ExtractedFrame;

interface OpenAiGateway
{
    public function transcribe(string $audioPath, string $model): string;

    /**
     * @param list<ExtractedFrame> $frames
     * @return list<array<string, mixed>>
     */
    public function describeFrames(array $frames, string $model): array;

    /** @param array<string, mixed> $context */
    public function generateRecipe(array $context, string $model): array;
}
