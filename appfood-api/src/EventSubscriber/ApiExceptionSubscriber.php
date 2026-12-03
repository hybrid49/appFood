<?php

namespace App\EventSubscriber;

use App\Exception\ApiProblem;
use Psr\Log\LoggerInterface;
use Symfony\Component\EventDispatcher\EventSubscriberInterface;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpKernel\Event\ExceptionEvent;
use Symfony\Component\HttpKernel\KernelEvents;

final class ApiExceptionSubscriber implements EventSubscriberInterface
{
    public function __construct(private readonly LoggerInterface $logger)
    {
    }

    public static function getSubscribedEvents(): array
    {
        return [KernelEvents::EXCEPTION => ['onException', 20]];
    }

    public function onException(ExceptionEvent $event): void
    {
        $request = $event->getRequest();
        if (!str_starts_with($request->getPathInfo(), '/api/')) {
            return;
        }

        $throwable = $event->getThrowable();
        if ($throwable instanceof ApiProblem) {
            $this->logger->warning('api_problem', [
                'code' => $throwable->errorCode,
                'status' => $throwable->status,
            ]);
            $event->setResponse(new JsonResponse([
                'error' => [
                    'code' => $throwable->errorCode,
                    'message' => $throwable->getMessage(),
                ],
            ], $throwable->status));

            return;
        }

        $this->logger->error('api_unexpected', [
            'type' => $throwable::class,
            'message' => $this->redact((string) $throwable->getMessage()),
        ]);
        $event->setResponse(new JsonResponse([
            'error' => [
                'code' => 'internal_error',
                'message' => 'L’analyse a échoué. Vous pouvez relancer.',
            ],
        ], 500));
    }

    private function redact(string $message): string
    {
        return (string) preg_replace('#[A-Za-z]:\\\\[^\s]+|/(?:[\w.-]+/)+[\w.-]+#', '[path]', $message);
    }
}
