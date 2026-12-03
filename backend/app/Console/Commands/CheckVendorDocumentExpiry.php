<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Models\VendorDocument;
use App\Models\VendorOnboardingReview;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class CheckVendorDocumentExpiry extends Command
{
    protected $signature = 'vendors:check-document-expiry';

    protected $description = 'Monitor vendor KYB & safety compliance documents for upcoming expiry (30/15/7 days) and mark expired mandatory documents.';

    public function handle(): int
    {
        $today = now()->startOfDay();
        $expiredCount = 0;
        $warningCount = 0;

        // 1. Mark newly expired documents and transition active vendors with mandatory expired docs to compliance restriction
        $expiredDocs = VendorDocument::query()
            ->with('vendor')
            ->whereNotNull('expiry_date')
            ->whereDate('expiry_date', '<', $today->toDateString())
            ->whereNotIn('verification_status', ['expired', 'rejected'])
            ->get();

        foreach ($expiredDocs as $doc) {
            DB::transaction(function () use ($doc, &$expiredCount): void {
                $doc->update(['verification_status' => 'expired']);
                $expiredCount++;

                $vendor = $doc->vendor;
                if ($vendor !== null && $doc->is_mandatory) {
                    $previous = (string) $vendor->onboarding_status;
                    if ($vendor->status === 'active' && $previous !== 'expired') {
                        $vendor->update([
                            'onboarding_status' => 'expired',
                            'compliance_expired_at' => now(),
                        ]);
                        VendorOnboardingReview::create([
                            'vendor_id' => $vendor->id,
                            'action' => 'expired',
                            'previous_status' => $previous,
                            'new_status' => 'expired',
                            'notes' => 'انتهت صلاحية الوثيقة الإلزامية: ' . $doc->title,
                            'metadata' => ['document_id' => $doc->id, 'document_type' => $doc->document_type],
                        ]);
                    }

                    DB::table('vendor_notifications')->insert([
                        'vendor_id' => $vendor->id,
                        'title' => 'انتهاء صلاحية وثيقة امتثال إلزامية',
                        'body' => "انتهت صلاحية وثيقة ({$doc->title}). يرجى رفع النسخة المجددة لضمان استمرارية الصلاحيات المالية والتشغيلية.",
                        'type' => 'compliance',
                        'read_at' => null,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                }
            });
        }

        // 2. Warn for documents expiring within 30 days (not notified in last 7 days)
        $expiringSoon = VendorDocument::query()
            ->with('vendor')
            ->whereNotNull('expiry_date')
            ->whereDate('expiry_date', '>=', $today->toDateString())
            ->whereDate('expiry_date', '<=', $today->copy()->addDays(30)->toDateString())
            ->whereIn('verification_status', ['approved', 'pending'])
            ->where(function ($q) use ($today): void {
                $q->whereNull('expiry_notified_at')
                    ->orWhere('expiry_notified_at', '<=', $today->copy()->subDays(7));
            })
            ->get();

        foreach ($expiringSoon as $doc) {
            $days = $doc->daysUntilExpiry() ?? 0;
            if (in_array($days, [30, 15, 7, 3, 1], true) || $doc->expiry_notified_at === null) {
                $doc->update(['expiry_notified_at' => now()]);
                if ($doc->vendor !== null) {
                    DB::table('vendor_notifications')->insert([
                        'vendor_id' => $doc->vendor->id,
                        'title' => 'تنبيه قرب انتهاء وثيقة رسمية',
                        'body' => "تنتهي صلاحية ({$doc->title}) خلال {$days} يومًا. يرجى المبادرة بتجديدها.",
                        'type' => 'compliance',
                        'read_at' => null,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                    $warningCount++;
                }
            }
        }

        $this->info("Processed vendor document expiry: {$expiredCount} expired, {$warningCount} warnings sent.");

        return self::SUCCESS;
    }
}
