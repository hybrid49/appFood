<?php

namespace App\Service\Video;

interface VideoProcessor
{
    public function probe(string $path): VideoProbe;

    public function extractAudio(string $videoPath, string $workDir, VideoProbe $probe): ?ExtractedAudio;

    /** @return list<ExtractedFrame> */
    public function extractFrames(string $videoPath, string $workDir, VideoProbe $probe): array;
}
