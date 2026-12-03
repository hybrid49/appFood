<?php

namespace App\Service\Video;

final class VideoProbe
{
    public function __construct(
        public readonly float $durationSeconds,
        public readonly bool $hasAudio,
        public readonly bool $hasVideo,
    ) {
    }
}
