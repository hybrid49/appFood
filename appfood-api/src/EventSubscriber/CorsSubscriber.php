<?php

namespace App\EventSubscriber;

use Symfony\Component\EventDispatcher\EventSubscriberInterface;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpKernel\Event\RequestEvent;
use Symfony\Component\HttpKernel\Event\ResponseEvent;
use Symfony\Component\HttpKernel\KernelEvents;

final class CorsSubscriber implements EventSubscriberInterface
{
    public function __construct(private readonly string $allowOrigin)
    {
    }

    public static function getSubscribedEvents(): array
    {
        return [
            KernelEvents::REQUEST => ['onRequest', 250],
            KernelEvents::RESPONSE => ['onResponse', 0],
        ];
    }

    public function onRequest(RequestEvent $event): void
    {
        if (!$event->isMainRequest() || $this->allowOrigin === '') {
            return;
        }
        $request = $event->getRequest();
        if ($request->getMethod() !== 'OPTIONS') {
            return;
        }
        if ($request->headers->get('Origin') !== $this->allowOrigin) {
            return;
        }
        $response = new Response('', 204);
        $this->apply($response);
        $event->setResponse($response);
    }

    public function onResponse(ResponseEvent $event): void
    {
        if ($this->allowOrigin === '' || !$event->isMainRequest()) {
            return;
        }
        $request = $event->getRequest();
        if (!str_starts_with($request->getPathInfo(), '/api/')) {
            return;
        }
        if ($request->headers->get('Origin') !== $this->allowOrigin) {
            return;
        }
        $this->apply($event->getResponse());
    }

    private function apply(Response $response): void
    {
        $response->headers->set('Access-Control-Allow-Origin', $this->allowOrigin);
        $response->headers->set('Vary', 'Origin');
        $response->headers->set('Access-Control-Allow-Headers', 'Content-Type');
        $response->headers->set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    }
}
