<?php

namespace App\Tests;

use App\Service\Video\ExtractedFrame;
use App\Service\Video\FfmpegVideoProcessor;
use App\Service\Video\FrameSelector;
use PHPUnit\Framework\TestCase;
use Symfony\Component\Process\Process;

final class FfmpegVideoProcessorTest extends TestCase
{
    private string $dir;

    protected function setUp(): void
    {
        if (!is_executable('/usr/bin/ffmpeg') && !is_executable('/usr/bin/ffprobe')) {
            $which = new Process(['which', 'ffmpeg']);
            $which->run();
            if (!$which->isSuccessful()) {
                self::markTestSkipped('ffmpeg est absent.');
            }
        }
        $this->dir = sys_get_temp_dir().'/appfood_ff_'.bin2hex(random_bytes(4));
        mkdir($this->dir);
    }

    protected function tearDown(): void
    {
        if (!is_dir($this->dir)) {
            return;
        }
        foreach (glob($this->dir.'/*') ?: [] as $file) {
            @unlink($file);
        }
        @rmdir($this->dir);
    }

    public function testExtractsAudioAndFrames(): void
    {
        $video = $this->dir.'/with-audio.mp4';
        $this->ffmpeg([
            '-y', '-f', 'lavfi', '-i', 'color=c=black:s=160x120:d=2',
            '-f', 'lavfi', '-i', 'sine=frequency=440:duration=2',
            '-shortest', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-c:a', 'aac',
            $video,
        ]);
        $processor = $this->processor();
        $probe = $processor->probe($video);
        self::assertTrue($probe->hasAudio);
        self::assertGreaterThan(0, $probe->durationSeconds);

        $audio = $processor->extractAudio($video, $this->dir, $probe);
        self::assertNotNull($audio);
        self::assertFileExists($audio->path);
        self::assertGreaterThan(0, filesize($audio->path));

        $frames = $processor->extractFrames($video, $this->dir, $probe);
        self::assertNotEmpty($frames);
        self::assertInstanceOf(ExtractedFrame::class, $frames[0]);
        self::assertFileExists($frames[0]->path);
    }

    public function testVideoWithoutAudioDoesNotProduceAnAudioFile(): void
    {
        $video = $this->dir.'/silent.mp4';
        $this->ffmpeg([
            '-y', '-f', 'lavfi', '-i', 'color=c=black:s=160x120:d=2',
            '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
            $video,
        ]);
        $processor = $this->processor();
        $probe = $processor->probe($video);
        self::assertFalse($probe->hasAudio);
        self::assertNull($processor->extractAudio($video, $this->dir, $probe));
    }

    public function testBrokenMediaRaisesAPublicError(): void
    {
        $video = $this->dir.'/broken.mp4';
        file_put_contents($video, 'pas une video');
        $this->expectExceptionMessage('Le traitement de la vidéo a échoué.');
        $this->processor()->probe($video);
    }

    private function processor(): FfmpegVideoProcessor
    {
        return new FfmpegVideoProcessor(new FrameSelector(), 'ffmpeg', 'ffprobe', 4, 2);
    }

    /** @param list<string> $arguments */
    private function ffmpeg(array $arguments): void
    {
        $process = new Process(['ffmpeg', ...$arguments]);
        $process->setTimeout(30);
        $process->run();
        if (!$process->isSuccessful()) {
            self::fail($process->getErrorOutput());
        }
    }
}
