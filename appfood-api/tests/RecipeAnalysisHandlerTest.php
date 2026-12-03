<?php

namespace App\Tests;

use App\Service\Recipe\RecipeAnalysisHandler;
use App\Service\Recipe\RecipeNormalizer;
use App\Service\Video\ExtractedAudio;
use App\Service\Video\ExtractedFrame;
use App\Service\Video\TempWorkspace;
use App\Service\Video\UploadedVideoGuard;
use App\Service\Video\VideoProbe;
use App\Service\Video\VideoProcessor;
use App\Tests\Double\FakeOpenAiGateway;
use PHPUnit\Framework\TestCase;
use Psr\Log\NullLogger;
use Symfony\Component\HttpFoundation\File\UploadedFile;

final class RecipeAnalysisHandlerTest extends TestCase
{
    public function testSkipsTranscriptionWhenTheVideoHasNoAudioAndDeletesTempFiles(): void
    {
        $source = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($source, 'video');
        $openai = new FakeOpenAiGateway();
        $handler = $this->handler($openai, new class implements VideoProcessor {
            public function probe(string $path): VideoProbe
            {
                return new VideoProbe(8, false, true);
            }

            public function extractAudio(string $videoPath, string $workDir, VideoProbe $probe): ?ExtractedAudio
            {
                return null;
            }

            public function extractFrames(string $videoPath, string $workDir, VideoProbe $probe): array
            {
                $frame = $workDir.'/frame.jpg';
                file_put_contents($frame, 'img');

                return [new ExtractedFrame($frame, 0)];
            }
        });

        $before = glob(sys_get_temp_dir().'/appfood_*', GLOB_ONLYDIR) ?: [];
        $recipe = $handler->handle(
            new UploadedFile($source, 'reel.mp4', 'video/mp4', null, true),
            'Caption',
            'https://www.instagram.com/reel/ABC123/',
            'instagram',
        );
        $after = glob(sys_get_temp_dir().'/appfood_*', GLOB_ONLYDIR) ?: [];

        self::assertSame(0, $openai->transcriptions);
        self::assertSame(1, $openai->visions);
        self::assertSame(1, $openai->recipes);
        self::assertFalse($recipe['analysis']['audioAvailable']);
        self::assertFalse($recipe['analysis']['transcriptionAvailable']);
        self::assertSame('https://www.instagram.com/reel/ABC123/', $recipe['source']['url']);
        self::assertSame($before, $after);
        @unlink($source);
    }

    public function testCleansUpWhenProcessingFails(): void
    {
        $source = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($source, 'video');
        $handler = $this->handler(new FakeOpenAiGateway(), new class implements VideoProcessor {
            public function probe(string $path): VideoProbe
            {
                throw new \RuntimeException('ffmpeg a échoué sur /tmp/secret.mp4');
            }

            public function extractAudio(string $videoPath, string $workDir, VideoProbe $probe): ?ExtractedAudio
            {
                return null;
            }

            public function extractFrames(string $videoPath, string $workDir, VideoProbe $probe): array
            {
                return [];
            }
        });

        try {
            $handler->handle(new UploadedFile($source, 'reel.mp4', 'video/mp4', null, true), null, null, 'instagram');
            self::fail('Une erreur de traitement doit remonter.');
        } catch (\RuntimeException) {
            $left = glob(sys_get_temp_dir().'/appfood_*', GLOB_ONLYDIR) ?: [];
            self::assertSame([], $left);
        } finally {
            @unlink($source);
        }
    }

    private function handler(FakeOpenAiGateway $openai, VideoProcessor $videos): RecipeAnalysisHandler
    {
        return new RecipeAnalysisHandler(
            new class(100000) extends UploadedVideoGuard {
                public function store(\Symfony\Component\HttpFoundation\File\UploadedFile $file, TempWorkspace $workspace): string
                {
                    $target = $workspace->directory.'/clip.mp4';
                    copy($file->getPathname(), $target);

                    return $target;
                }
            },
            $videos,
            $openai,
            new RecipeNormalizer(),
            new NullLogger(),
            'gpt-4o-mini-transcribe',
            'gpt-4o-mini',
            'gpt-4o-mini',
            180,
        );
    }
}
