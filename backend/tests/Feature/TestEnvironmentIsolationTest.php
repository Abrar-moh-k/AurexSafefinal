<?php

declare(strict_types=1);

namespace Tests\Feature;

use Tests\TestCase;

final class TestEnvironmentIsolationTest extends TestCase
{
    public function test_phpunit_forces_isolated_runtime_configuration(): void
    {
        $this->assertSame('testing', app()->environment());
        $this->assertFalse((bool) config('app.debug'));
        $this->assertNotSame('', (string) config('app.key'));

        $this->assertSame('sqlite', config('database.default'));
        $this->assertSame(':memory:', config('database.connections.sqlite.database'));
        $this->assertSame('array', config('cache.default'));
        $this->assertSame('array', config('session.driver'));
        $this->assertSame('array', config('mail.default'));
        $this->assertSame('sync', config('queue.default'));
    }
}
