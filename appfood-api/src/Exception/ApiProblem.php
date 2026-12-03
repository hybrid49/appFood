<?php

namespace App\Exception;

final class ApiProblem extends \RuntimeException
{
    public function __construct(
        public readonly string $errorCode,
        string $publicMessage,
        public readonly int $status,
        ?\Throwable $previous = null,
    ) {
        parent::__construct($publicMessage, $status, $previous);
    }
}
