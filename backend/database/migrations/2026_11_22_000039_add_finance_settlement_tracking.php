<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Adds settlement tracking to the finance approval workflow.
 *
 * The workflow is: maker creates -> independent checker decides -> (provider
 * confirms) -> settlement moves money exactly once. These columns record who
 * executed the settlement and when, so a settlement can never be replayed
 * silently and can be reconciled against the provider statement.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('refund_requests')) {
            Schema::table('refund_requests', function (Blueprint $table): void {
                if (!Schema::hasColumn('refund_requests', 'settled_by')) {
                    $table->foreignId('settled_by')->nullable()->after('reviewed_by')->constrained('users')->nullOnDelete();
                }
                if (!Schema::hasColumn('refund_requests', 'settled_at')) {
                    $table->timestamp('settled_at')->nullable()->after('reviewed_at');
                }
            });
        }

        if (Schema::hasTable('withdrawal_requests')) {
            Schema::table('withdrawal_requests', function (Blueprint $table): void {
                if (!Schema::hasColumn('withdrawal_requests', 'settled_by')) {
                    $table->foreignId('settled_by')->nullable()->after('reviewed_by')->constrained('users')->nullOnDelete();
                }
                if (!Schema::hasColumn('withdrawal_requests', 'settled_at')) {
                    $table->timestamp('settled_at')->nullable()->after('reviewed_at');
                }
            });
        }

        if (Schema::hasTable('users') && !$this->hasIndex('users', 'users_role_status_index')) {
            Schema::table('users', function (Blueprint $table): void {
                $table->index(['role', 'status'], 'users_role_status_index');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('refund_requests')) {
            Schema::table('refund_requests', function (Blueprint $table): void {
                if (Schema::hasColumn('refund_requests', 'settled_by')) {
                    $table->dropConstrainedForeignId('settled_by');
                }
                if (Schema::hasColumn('refund_requests', 'settled_at')) {
                    $table->dropColumn('settled_at');
                }
            });
        }

        if (Schema::hasTable('withdrawal_requests')) {
            Schema::table('withdrawal_requests', function (Blueprint $table): void {
                if (Schema::hasColumn('withdrawal_requests', 'settled_by')) {
                    $table->dropConstrainedForeignId('settled_by');
                }
                if (Schema::hasColumn('withdrawal_requests', 'settled_at')) {
                    $table->dropColumn('settled_at');
                }
            });
        }

        if (Schema::hasTable('users') && $this->hasIndex('users', 'users_role_status_index')) {
            Schema::table('users', function (Blueprint $table): void {
                $table->dropIndex('users_role_status_index');
            });
        }
    }

    private function hasIndex(string $tableName, string $indexName): bool
    {
        $connection = Schema::getConnection();
        $driver = $connection->getDriverName();
        $table = $connection->getTablePrefix() . $tableName;

        if ($driver === 'sqlite') {
            $rows = $connection->select("PRAGMA index_list('" . $table . "')");

            return collect($rows)->contains(static fn ($row): bool => ($row->name ?? null) === $indexName);
        }

        $rows = $connection->select('SHOW INDEX FROM `' . $table . '` WHERE Key_name = ?', [$indexName]);

        return $rows !== [];
    }
};
