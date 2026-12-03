<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminActivityLogResource;
use App\Models\ActivityLog;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminActivityLogController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate(['search' => ['nullable', 'string', 'max:120'], 'action' => ['nullable', 'string', 'max:120'], 'date_from' => ['nullable', 'date'], 'date_to' => ['nullable', 'date', 'after_or_equal:date_from'], 'per_page' => ['nullable', 'integer', 'min:1', 'max:100']]);
        $query = ActivityLog::query()->with('user:id,name,email')->when(!empty($filters['search']), fn ($builder) => $builder->where(function ($q) use ($filters): void { $term = trim($filters['search']); $q->where('description', 'like', '%' . $term . '%')->orWhere('action', 'like', '%' . $term . '%')->orWhereHas('user', fn ($user) => $user->where('name', 'like', '%' . $term . '%')->orWhere('email', 'like', '%' . $term . '%')); }))->when(!empty($filters['action']), fn ($builder) => $builder->where('action', $filters['action']))->when(!empty($filters['date_from']), fn ($builder) => $builder->where('created_at', '>=', $filters['date_from'] . ' 00:00:00'))->when(!empty($filters['date_to']), fn ($builder) => $builder->where('created_at', '<=', $filters['date_to'] . ' 23:59:59'))->latest();
        $page = $query->paginate((int) ($filters['per_page'] ?? 30))->withQueryString();
        return response()->json(['success' => true, 'data' => AdminActivityLogResource::collection($page->items()), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()]]);
    }
}
