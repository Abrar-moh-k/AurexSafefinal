<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Illuminate\Validation\ValidationException;

class DeliveryDocumentService
{
    public const TYPES = [
        'national_id',
        'driver_license',
        'vehicle_registration',
        'vehicle_insurance',
        'profile_photo',
        'criminal_record',
    ];

    public const MAX_BYTES = 5 * 1024 * 1024;

    public function upsert(DeliveryDriver $driver, array $data, ?UploadedFile $file = null): DeliveryDocument
    {
        if ($file !== null) {
            if (!$file->isValid()) {
                throw ValidationException::withMessages(['file' => 'تعذر قراءة الملف المرفوع.']);
            }
            if ($file->getSize() > self::MAX_BYTES) {
                throw ValidationException::withMessages(['file' => 'حجم الملف يتجاوز 5 ميجابايت.']);
            }
        }

        // New uploads never go to the public webroot. Keep the replaced file:
        // it can be needed as evidence and storage cleanup requires a separate
        // retention policy. Remove only this new file on a failed DB mutation.
        $path = $file?->store('delivery/documents/' . $driver->id, 'local');
        if ($file !== null && ($path === false || $path === null)) {
            throw ValidationException::withMessages(['file' => 'تعذر حفظ الملف في مساحة التخزين الخاصة.']);
        }
        try {
            return DB::transaction(function () use ($driver, $data, $path): DeliveryDocument {
                $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
                $existing = $lockedDriver->documents()->where('document_type', $data['document_type'])->lockForUpdate()->first();
                if ($existing !== null) {
                    $existing->update([
                        'document_number' => $data['document_number'] ?? $existing->document_number,
                        'file_path' => $path ?? $existing->file_path,
                        'disk' => $path !== null ? 'local' : $existing->disk,
                        'issued_at' => $data['issued_at'] ?? $existing->issued_at,
                        'expires_at' => $data['expires_at'] ?? $existing->expires_at,
                        'review_status' => 'pending',
                        'reviewed_by' => null,
                        'reviewed_at' => null,
                        'rejection_reason' => null,
                    ]);
                    return $existing->fresh();
                }
                return $lockedDriver->documents()->create([
                    'document_type' => $data['document_type'],
                    'document_number' => $data['document_number'] ?? null,
                    'file_path' => $path,
                    'disk' => 'local',
                    'issued_at' => $data['issued_at'] ?? null,
                    'expires_at' => $data['expires_at'] ?? null,
                    'review_status' => 'pending',
                ]);
            });
        } catch (\Throwable $exception) {
            if (is_string($path)) {
                Storage::disk('local')->delete($path);
            }
            throw $exception;
        }
    }

    /** Called only after the controller's owner or admin authorization check. */
    public function download(DeliveryDocument $document): StreamedResponse
    {
        $disk = $document->disk ?: 'public';
        $path = (string) ($document->file_path ?? '');
        $prefix = 'delivery/documents/' . $document->delivery_driver_id . '/';
        abort_unless(in_array($disk, ['local', 'public'], true)
            && str_starts_with($path, $prefix)
            && !str_contains($path, '..')
            && !str_contains($path, "\\")
            && Storage::disk($disk)->exists($path), 404, 'ملف الوثيقة غير متاح.');
        $ext = strtolower(pathinfo($path, PATHINFO_EXTENSION));
        if (!in_array($ext, ['jpg', 'jpeg', 'png', 'webp', 'pdf'], true)) {
            $ext = 'bin';
        }
        return Storage::disk($disk)->download($path, 'delivery-document-' . $document->id . '.' . $ext, [
            'Cache-Control' => 'private, no-store, max-age=0',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    /**
     * Check whether a driver is legally allowed to go on-shift.
     *
     * Requires at least one approved document, zero non-approved documents,
     * and zero expired documents.
     *
     * @return array{allowed:bool, code?:string, message?:string}
     */
    public function shiftEligibility(DeliveryDriver $driver): array
    {
        $approvedDocs = $driver->documents()->where('review_status', 'approved')->count();
        $blockingDocs = $driver->documents()->where('review_status', '!=', 'approved')->count();
        $expiredDocs = $driver->documents()
            ->whereNotNull('expires_at')
            ->whereDate('expires_at', '<', now()->toDateString())
            ->count();

        if ($approvedDocs === 0 || $blockingDocs > 0) {
            return [
                'allowed' => false,
                'code' => 'documents_pending',
                'message' => 'لا يمكن بدء المناوبة قبل اعتماد جميع وثائقك من الإدارة.',
            ];
        }

        if ($expiredDocs > 0) {
            return [
                'allowed' => false,
                'code' => 'documents_expired',
                'message' => 'توجد وثائق منتهية الصلاحية، يرجى تحديثها قبل بدء المناوبة.',
            ];
        }

        return ['allowed' => true];
    }
}
