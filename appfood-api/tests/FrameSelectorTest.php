<?php

namespace App\Tests;

use App\Service\Video\FrameSelector;
use PHPUnit\Framework\TestCase;

final class FrameSelectorTest extends TestCase
{
    public function testKeepsTheBaseIntervalForShortVideos(): void
    {
        $selector = new FrameSelector();
        self::assertSame(2, $selector->sampleInterval(12, 8, 2));
    }

    public function testSpacesFramesWhenTheVideoIsLong(): void
    {
        $selector = new FrameSelector();
        $interval = $selector->sampleInterval(180, 8, 2);
        self::assertGreaterThan(2, $interval);
        self::assertLessThanOrEqual(8, (int) ceil(180 / $interval));
    }
}
