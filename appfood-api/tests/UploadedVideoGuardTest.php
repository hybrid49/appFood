<?php

namespace App\Tests;

use App\Exception\ApiProblem;
use App\Service\Video\TempWorkspace;
use App\Service\Video\UploadedVideoGuard;
use PHPUnit\Framework\TestCase;
use Symfony\Component\HttpFoundation\File\UploadedFile;

final class UploadedVideoGuardTest extends TestCase
{
    public function testRejectsAScriptRenamedAsVideo(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($path, "<?php echo 'no';");
        $workspace = new TempWorkspace();
        try {
            $file = new UploadedFile($path, 'evil.php', 'video/mp4', null, true);
            $this->expectException(ApiProblem::class);
            (new UploadedVideoGuard(1024))->store($file, $workspace);
        } finally {
            $workspace->cleanup();
            @unlink($path);
        }
    }

    public function testRejectsAnEmptyFileAndDeletesTheWorkspace(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($path, '');
        $workspace = new TempWorkspace();
        $directory = $workspace->directory;
        try {
            $file = new UploadedFile($path, 'empty.mp4', 'video/mp4', null, true);
            (new UploadedVideoGuard(1024))->store($file, $workspace);
            self::fail('Un fichier vide doit être refusé.');
        } catch (ApiProblem $problem) {
            self::assertSame('invalid_video', $problem->errorCode);
        } finally {
            $workspace->cleanup();
            @unlink($path);
        }
        self::assertDirectoryDoesNotExist($directory);
    }

    public function testRejectsOversizedFiles(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($path, str_repeat('a', 40));
        $workspace = new TempWorkspace();
        try {
            $file = new UploadedFile($path, 'big.mp4', 'video/mp4', null, true);
            $this->expectException(ApiProblem::class);
            (new UploadedVideoGuard(10))->store($file, $workspace);
        } finally {
            $workspace->cleanup();
            @unlink($path);
        }
    }
}
