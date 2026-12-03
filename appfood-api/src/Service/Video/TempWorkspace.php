<?php

namespace App\Service\Video;

use App\Exception\ApiProblem;

final class TempWorkspace
{
    public readonly string $directory;

    public function __construct()
    {
        $this->directory = sys_get_temp_dir().'/appfood_'.bin2hex(random_bytes(8));
        if (!mkdir($this->directory, 0700, true) && !is_dir($this->directory)) {
            throw new ApiProblem('storage_failed', 'Le traitement n’a pas pu démarrer.', 500);
        }
    }

    public function cleanup(): void
    {
        if (!is_dir($this->directory)) {
            return;
        }

        $iterator = new \RecursiveIteratorIterator(
            new \RecursiveDirectoryIterator($this->directory, \FilesystemIterator::SKIP_DOTS),
            \RecursiveIteratorIterator::CHILD_FIRST,
        );
        foreach ($iterator as $file) {
            $path = $file->getPathname();
            if ($file->isDir()) {
                @rmdir($path);
            } else {
                @unlink($path);
            }
        }
        @rmdir($this->directory);
    }
}
