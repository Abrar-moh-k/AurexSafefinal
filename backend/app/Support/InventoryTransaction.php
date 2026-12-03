<?php

declare(strict_types=1);

namespace App\Support;

use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

/**
 * Retry whole local inventory transactions after a database-confirmed rollback.
 * Callbacks must contain database work only, never external side effects.
 * Laravel 11 does not recognise MariaDB's 1020 snapshot conflict as retryable.
 */
final class InventoryTransaction
{
    private static int $ownedDepth = 0;

    public static function run(callable $callback, int $attempts = 3): mixed
    {
        // Do not nest savepoints within one owned operation: MySQL deadlocks
        // roll back the entire transaction, not just the innermost savepoint.
        if (self::$ownedDepth > 0) return $callback();
        $owned = static function () use ($callback): mixed {
            self::$ownedDepth++;
            try {
                return $callback();
            } finally {
                self::$ownedDepth--;
            }
        };
        if (DB::transactionLevel() > 0) {
            // External transaction (e.g. a test) owns retries; retain a
            // savepoint so a failed operation cannot partially modify it.
            return DB::transaction($owned);
        }
        for ($attempt = 1; ; $attempt++) {
            try {
                return DB::transaction($owned);
            } catch (QueryException $e) {
                $driver = DB::connection()->getDriverName();
                $state = (string) $e->getCode();
                $vendorCode = (int) ($e->errorInfo[1] ?? 0);
                $retryable = ($driver === 'mysql' && in_array($vendorCode, [1020, 1205, 1213], true))
                    || ($driver === 'pgsql' && in_array($state, ['40001', '40P01'], true))
                    || ($driver === 'sqlite' && in_array($vendorCode, [5, 6], true));
                if (!$retryable || $attempt >= $attempts) throw $e;
                usleep(10000 * $attempt);
            }
        }
    }
}
