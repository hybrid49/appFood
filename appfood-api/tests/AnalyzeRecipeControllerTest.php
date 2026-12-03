<?php

namespace App\Tests;

use Symfony\Bundle\FrameworkBundle\Test\WebTestCase;
use Symfony\Component\HttpFoundation\File\UploadedFile;

final class AnalyzeRecipeControllerTest extends WebTestCase
{
    public function testHealth(): void
    {
        $client = static::createClient();
        $client->request('GET', '/api/health');
        self::assertResponseIsSuccessful();
        self::assertSame(['status' => 'ok'], json_decode($client->getResponse()->getContent() ?: '', true));
    }

    public function testMissingVideo(): void
    {
        $client = static::createClient();
        $client->request('POST', '/api/recipes/analyze');
        self::assertResponseStatusCodeSame(422);
        $payload = json_decode($client->getResponse()->getContent() ?: '', true);
        self::assertSame('missing_video', $payload['error']['code']);
        self::assertStringNotContainsString('/tmp', $client->getResponse()->getContent() ?: '');
    }

    public function testRejectsAForbiddenFormat(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($path, "<?php echo 'no';");
        $client = static::createClient();
        $client->request('POST', '/api/recipes/analyze', [], [
            'video' => new UploadedFile($path, 'reel.php', 'video/mp4', null, true),
        ]);
        self::assertResponseStatusCodeSame(415);
        $payload = json_decode($client->getResponse()->getContent() ?: '', true);
        self::assertSame('unsupported_media', $payload['error']['code']);
        self::assertStringNotContainsString($path, $client->getResponse()->getContent() ?: '');
        @unlink($path);
    }

    public function testRejectsAnInvalidSourceUrl(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'appfood');
        file_put_contents($path, 'x');
        $client = static::createClient();
        $client->request('POST', '/api/recipes/analyze', [
            'sourceUrl' => 'javascript:alert(1)',
        ], [
            'video' => new UploadedFile($path, 'reel.mp4', 'video/mp4', null, true),
        ]);
        self::assertContains($client->getResponse()->getStatusCode(), [415, 422]);
        @unlink($path);
    }
}
