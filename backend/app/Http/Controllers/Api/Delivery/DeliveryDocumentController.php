<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliveryDocumentRequest;
use App\Http\Resources\DeliveryDocumentResource;
use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Services\Delivery\DeliveryDocumentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class DeliveryDocumentController extends Controller
{
    public const TYPES = DeliveryDocumentService::TYPES;

    public function __construct(private readonly DeliveryDocumentService $documents) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $documents = $driver->documents()
            ->latest()
            ->get()
            ->map(static fn (DeliveryDocument $doc): array => self::payload($doc))
            ->all();

        return response()->json([
            'success' => true,
            'data' => $documents,
            'meta' => [
                'required_types' => self::TYPES,
                'approved' => count(array_filter($documents, static fn (array $d): bool => $d['review_status'] === 'approved')),
                'pending' => count(array_filter($documents, static fn (array $d): bool => $d['review_status'] === 'pending')),
                'rejected' => count(array_filter($documents, static fn (array $d): bool => $d['review_status'] === 'rejected')),
                'expiring_soon' => count(array_filter($documents, static fn (array $d): bool => $d['expires_soon'])),
            ],
        ]);
    }

    public function store(DeliveryDocumentRequest $request): JsonResponse
    {
        $driver = $this->driver($request);
        $document = $this->documents->upsert(
            $driver,
            $request->validated(),
            $request->file('file'),
        );

        return response()->json([
            'success' => true,
            'message' => 'تم رفع الوثيقة وهي الآن قيد مراجعة الإدارة.',
            'data' => self::payload($document),
        ], Response::HTTP_CREATED);
    }

    public function download(Request $request, int $document): StreamedResponse
    {
        $driver = $this->driver($request);
        $model = $driver->documents()->findOrFail($document);
        return $this->documents->download($model);
    }

    public function update(Request $request, int $document): JsonResponse
    {
        $driver = $this->driver($request);
        $model = $driver->documents()->findOrFail($document);

        abort_if($model->review_status === 'approved', Response::HTTP_FORBIDDEN, 'الوثيقة المعتمدة لا يمكن تعديلها. ارفع نسخة جديدة للمراجعة.');

        $data = $request->validate([
            'document_number' => ['nullable', 'string', 'max:120'],
            'issued_at' => ['nullable', 'date', 'before_or_equal:today'],
            'expires_at' => ['nullable', 'date'],
        ]);

        $model->update($data);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث بيانات الوثيقة.',
            'data' => self::payload($model->fresh()),
        ]);
    }

    public function destroy(Request $request, int $document): JsonResponse
    {
        $driver = $this->driver($request);
        [$disk, $path] = DB::transaction(function () use ($driver, $document): array {
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $model = $lockedDriver->documents()->lockForUpdate()->findOrFail($document);
            abort_if($model->review_status === 'approved', Response::HTTP_FORBIDDEN, 'لا يمكن حذف وثيقة معتمدة لأنها مطلوبة قانونيًا. ارفع نسخة محدثة بدلًا من ذلك.');
            $disk = $model->disk ?: 'public';
            $path = $model->file_path;
            abort_unless(in_array($disk, ['local', 'public'], true), 422, 'مساحة تخزين الوثيقة غير مدعومة.');
            if ($path !== null) {
                abort_unless(str_starts_with($path, 'delivery/documents/' . $lockedDriver->id . '/')
                    && !str_contains($path, '..') && !str_contains($path, "\\"), 422, 'مسار الوثيقة غير صالح.');
                // Never delete a file referenced by another record.
                if (DeliveryDocument::query()->where('id', '!=', $model->id)->where('disk', $disk)->where('file_path', $path)->exists()) {
                    $path = null;
                }
            }
            $model->delete();
            return [$disk, $path];
        });
        // Delete only after the DB change commits. A failed deletion leaves an
        // orphan for the retention process rather than losing a live record.
        if ($path !== null) {
            Storage::disk($disk)->delete($path);
        }

        return response()->json(['success' => true, 'message' => 'تم حذف الوثيقة.']);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');

        return $driver;
    }

    public static function payload(DeliveryDocument $document): array
    {
        return (new DeliveryDocumentResource($document))->resolve();
    }
}
