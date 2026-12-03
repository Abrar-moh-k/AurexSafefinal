<?php
declare(strict_types=1);
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void {
        if (!Schema::hasTable('personal_access_tokens')) return;
        $needId = !Schema::hasColumn('personal_access_tokens', 'device_identifier');
        $needPlat = !Schema::hasColumn('personal_access_tokens', 'platform');
        if (!$needId && !$needPlat) return;
        Schema::table('personal_access_tokens', function (Blueprint $t) use ($needId, $needPlat): void {
            if ($needId)   $t->string('device_identifier', 191)->nullable();
            if ($needPlat) $t->string('platform', 30)->nullable();
        });
    }
    public function down(): void { /* no-op */ }
};