<?php

namespace App\Service\Video;

use App\Exception\ApiProblem;
use Symfony\Component\Process\Exception\ProcessTimedOutException;
use Symfony\Component\Process\Process;

final class FfmpegVideoProcessor implements VideoProcessor
{
    public function __construct(
        private readonly FrameSelector $frames,
        private readonly string $ffmpegBinary,
        private readonly string $ffprobeBinary,
        private readonly int $maxFrames,
        private readonly int $frameIntervalSeconds,
    ) {
    }

    public function probe(string $path): VideoProbe
    {
        $output = $this->run([
            $this->ffprobeBinary,
            '-v', 'error',
            '-print_format', 'json',
            '-show_format',
            '-show_streams',
            $path,
        ]);
        $decoded = json_decode($output, true);
        if (!is_array($decoded)) {
            throw new ApiProblem('media_processing_failed', 'Le traitement de la vidéo a échoué.', 422);
        }

        $hasAudio = false;
        $hasVideo = false;
        foreach ($decoded['streams'] ?? [] as $stream) {
            if (!is_array($stream)) {
                continue;
            }
            $type = $stream['codec_type'] ?? '';
            if ($type === 'audio') {
                $hasAudio = true;
            }
            if ($type === 'video') {
                $hasVideo = true;
            }
        }
        if (!$hasVideo) {
            throw new ApiProblem('invalid_video', 'Le fichier ne contient pas de piste vidéo.', 422);
        }

        $duration = 0.0;
        if (isset($decoded['format']['duration'])) {
            $duration = (float) $decoded['format']['duration'];
        }

        return new VideoProbe($duration, $hasAudio, true);
    }

    public function extractAudio(string $videoPath, string $workDir, VideoProbe $probe): ?ExtractedAudio
    {
        if (!$probe->hasAudio) {
            return null;
        }

        $target = $workDir.'/audio.m4a';
        $this->run([
            $this->ffmpegBinary,
            '-y',
            '-i', $videoPath,
            '-vn',
            '-ac', '1',
            '-ar', '16000',
            '-c:a', 'aac',
            '-b:a', '64k',
            $target,
        ]);
        if (!is_file($target) || filesize($target) === 0) {
            return null;
        }
        if (filesize($target) > 24_000_000) {
            throw new ApiProblem('audio_too_large', 'La piste audio dépasse la taille acceptée pour la transcription.', 422);
        }

        return new ExtractedAudio($target);
    }

    public function extractFrames(string $videoPath, string $workDir, VideoProbe $probe): array
    {
        $interval = $this->frames->sampleInterval(
            (int) ceil($probe->durationSeconds),
            $this->maxFrames,
            $this->frameIntervalSeconds,
        );
        $pattern = $workDir.'/frame_%03d.jpg';
        $this->run([
            $this->ffmpegBinary,
            '-y',
            '-i', $videoPath,
            '-vf', sprintf('fps=1/%d,scale=768:-2', $interval),
            '-frames:v', (string) $this->maxFrames,
            '-q:v', '5',
            $pattern,
        ]);

        $files = glob($workDir.'/frame_*.jpg') ?: [];
        sort($files);
        $extracted = [];
        foreach (array_slice($files, 0, $this->maxFrames) as $index => $file) {
            $extracted[] = new ExtractedFrame($file, $index * $interval);
        }

        return $extracted;
    }

    /** @param list<string> $command */
    private function run(array $command): string
    {
        $process = new Process($command);
        $process->setTimeout(120);
        try {
            $process->run();
        } catch (ProcessTimedOutException $exception) {
            throw new ApiProblem('timeout', 'Le traitement de la vidéo a expiré.', 504, $exception);
        }
        if (!$process->isSuccessful()) {
            throw new ApiProblem('media_processing_failed', 'Le traitement de la vidéo a échoué.', 422);
        }

        return $process->getOutput();
    }
}
