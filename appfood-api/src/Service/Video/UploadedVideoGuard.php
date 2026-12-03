<?php

namespace App\Service\Video;

use App\Exception\ApiProblem;
use Symfony\Component\HttpFoundation\File\UploadedFile;

class UploadedVideoGuard
{
    private const ALLOWED_MIME = [
        'video/mp4' => 'mp4',
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        'video/x-matroska' => 'mkv',
        'video/3gpp' => '3gp',
        'video/3gpp2' => '3gp',
    ];

    public function __construct(private readonly int $maxBytes)
    {
    }

    public function store(UploadedFile $file, TempWorkspace $workspace): string
    {
        if (!$file->isValid()) {
            throw new ApiProblem('invalid_video', 'Le fichier vidéo est invalide.', 422);
        }

        $size = $file->getSize();
        if ($size === false || $size <= 0) {
            throw new ApiProblem('invalid_video', 'Le fichier vidéo est vide.', 422);
        }
        if ($size > $this->maxBytes) {
            throw new ApiProblem('video_too_large', 'La vidéo dépasse la taille maximale autorisée.', 413);
        }

        $pathname = $file->getPathname();
        $mime = (new \finfo(FILEINFO_MIME_TYPE))->file($pathname) ?: '';
        if ($this->isDangerousMime($mime)) {
            throw new ApiProblem('unsupported_media', 'Format de fichier refusé.', 415);
        }

        $extension = self::ALLOWED_MIME[$mime] ?? null;
        if ($extension === null) {
            throw new ApiProblem('unsupported_media', 'Format vidéo non pris en charge.', 415);
        }

        $name = bin2hex(random_bytes(16)).'.'.$extension;
        $file->move($workspace->directory, $name);
        $stored = $workspace->directory.'/'.$name;
        if (!is_file($stored) || filesize($stored) === 0) {
            throw new ApiProblem('invalid_video', 'Le fichier vidéo est vide.', 422);
        }

        return $stored;
    }

    private function isDangerousMime(string $mime): bool
    {
        $mime = strtolower($mime);

        return str_starts_with($mime, 'text/')
            || str_contains($mime, 'php')
            || str_contains($mime, 'javascript')
            || $mime === 'image/svg+xml'
            || str_contains($mime, 'executable')
            || str_contains($mime, 'x-httpd')
            || str_contains($mime, 'x-shellscript');
    }
}
