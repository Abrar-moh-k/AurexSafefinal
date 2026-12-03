<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminUserResource;
use App\Models\User;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminUserController extends Controller
{
    private const MANAGEABLE_ROLES = ['customer', 'vendor', 'delivery'];

    public function index(Request $request): JsonResponse
    {
        $query = User::query()->with(['vendor', 'deliveryDriver'])->whereIn('role', self::MANAGEABLE_ROLES);
        $this->filter($request, $query);
        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminUserResource::collection($paginator)->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => [
                'total' => User::query()->whereIn('role', self::MANAGEABLE_ROLES)->count(),
                'customers' => User::query()->where('role', 'customer')->count(),
                'vendors' => User::query()->where('role', 'vendor')->count(),
                'delivery' => User::query()->where('role', 'delivery')->count(),
                'active' => User::query()->whereIn('role', self::MANAGEABLE_ROLES)->where('status', 'active')->count(),
                'suspended' => User::query()->whereIn('role', self::MANAGEABLE_ROLES)->where('status', 'suspended')->count(),
            ],
        ]);
    }

    public function show(User $user): JsonResponse
    {
        if ($user->role === 'admin') {
            return response()->json(['success' => false, 'message' => 'لا يمكن إدارة حساب أدمن من هذه الشاشة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        return response()->json([
            'success' => true,
            'data' => (new AdminUserResource($user->load('vendor')))->resolve(),
        ]);
    }

    public function updateStatus(Request $request, User $user, ActivityLogger $activityLogger): JsonResponse
    {
        if ($user->role === 'admin') {
            return response()->json(['success' => false, 'message' => 'لا يمكن تغيير حالة حساب أدمن من هذه الشاشة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $data = $request->validate([
            'status' => ['required', 'in:active,suspended'],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $oldStatus = $user->status;

        DB::transaction(function () use ($user, $data, $oldStatus, $request, $activityLogger): void {
            $user->update([
                'status' => $data['status'],
                'status_reason' => $data['reason'] ?? null,
                'status_changed_at' => now(),
            ]);

            if ($user->isVendor() && $user->vendor !== null) {
                $user->vendor->update([
                    'status' => $data['status'],
                    'status_reason' => $data['reason'] ?? null,
                    'suspended_at' => $data['status'] === 'suspended' ? now() : null,
                ]);
            }

            if ($user->role === 'delivery' && $user->deliveryDriver !== null) {
                $user->deliveryDriver->update([
                    'status' => $data['status'],
                    'is_available' => $data['status'] === 'active' ? $user->deliveryDriver->is_available : false,
                ]);
            }

            if ($data['status'] !== 'active') {
                $user->tokens()->delete();
            }

            $activityLogger->record(
                $request,
                'admin.user.status_updated',
                $user,
                'تم تغيير حالة المستخدم.',
                ['from' => $oldStatus, 'to' => $data['status'], 'reason' => $data['reason'] ?? null],
            );
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة المستخدم.',
            'data' => (new AdminUserResource($user->fresh()->load('vendor')))->resolve(),
        ]);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static fn ($builder) => $builder
                ->where('name', 'like', '%' . $search . '%')
                ->orWhere('email', 'like', '%' . $search . '%')
                ->orWhere('phone', 'like', '%' . $search . '%'));
        }
        if ($request->filled('role') && in_array($request->string('role')->toString(), self::MANAGEABLE_ROLES, true)) {
            $query->where('role', $request->string('role')->toString());
        }
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
    }

    private function meta($paginator): array
    {
        return [
            'current_page' => $paginator->currentPage(),
            'last_page' => $paginator->lastPage(),
            'per_page' => $paginator->perPage(),
            'total' => $paginator->total(),
        ];
    }
}
