<?php

namespace App\Service\Video;

/**
 * Choisit l'intervalle d'extraction pour rester sous le nombre maximal d'images.
 * Une stratégie plus fine pourra remplacer cette classe plus tard.
 */
final class FrameSelector
{
    public function sampleInterval(int $durationSeconds, int $maxFrames, int $baseInterval): int
    {
        $base = max(1, $baseInterval);
        $limit = max(1, $maxFrames);
        if ($durationSeconds <= 0) {
            return $base;
        }
        $natural = (int) ceil($durationSeconds / $base);
        if ($natural <= $limit) {
            return $base;
        }

        return (int) max($base, ceil($durationSeconds / $limit));
    }
}
