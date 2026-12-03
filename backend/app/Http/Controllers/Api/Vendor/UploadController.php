<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class UploadController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $request->validate([
            'file' => [
                'required',
                'file',
                'max:20480',
                function (string $attribute, mixed $value, \Closure $fail): void {
                    $ext = strtolower((string) $value->getClientOriginalExtension());
                    $allowedExt = ['jpg', 'jpeg', 'png', 'webp', 'pdf', 'glb', 'gltf'];
                    if (!in_array($ext, $allowedExt, true)) {
                        $fail('امتداد الملف غير مدعوم. يُسمح بصور المنتجات، ملفات PDF، ونماذج GLB/GLTF.');
                    }
                },
            ],
        ]);

        $file = $request->file('file');
        $path = $file->store('aurexsafe-vendors/' . $vendor->id, 'public');

        return response()->json([
            'success' => true,
            'data' => [
                'url' => Storage::disk('public')->url($path),
                'path' => $path,
                'name' => $file->getClientOriginalName(),
                'mime_type' => $file->getMimeType(),
                'size' => $file->getSize(),
            ],
        ], 201);
    }
}
