<?php

namespace App\Service\Video;

final class ExtractedFrame
{
    public function __construct(
        public readonly string $path,
        public readonly int $timestampSeconds,
    ) {
    }
}
