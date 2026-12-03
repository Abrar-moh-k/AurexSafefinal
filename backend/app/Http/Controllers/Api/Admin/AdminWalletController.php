<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminWalletResource;
use App\Http\Resources\AdminWalletTransactionResource;
use App\Models\VendorWallet;
use App\Models\WalletTransaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminWalletController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate(['search' => ['nullable', 'string', 'max:120'], 'status' => ['nullable', 'in:active,blocked,review'], 'per_page' => ['nullable', 'integer', 'min:1', 'max:100']]);
        $query = VendorWallet::query()->with('vendor:id,store_name')->when(!empty($filters['search']), fn ($builder) => $builder->whereHas('vendor', fn ($vendor) => $vendor->where('store_name', 'like', '%' . trim($filters['search']) . '%')))->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']))->latest(); $page = $query->paginate((int) ($filters['per_page'] ?? 20))->withQueryString();
        $statsQuery = VendorWallet::query()->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']));
        return response()->json(['success' => true, 'data' => AdminWalletResource::collection($page->items()), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()], 'stats' => ['balance' => (float) (clone $statsQuery)->sum('balance'), 'pending_balance' => (float) (clone $statsQuery)->sum('pending_balance'), 'lifetime_earnings' => (float) (clone $statsQuery)->sum('lifetime_earnings'), 'total_withdrawn' => (float) (clone $statsQuery)->sum('total_withdrawn')]]);
    }

    public function show(VendorWallet $wallet): JsonResponse
    {
        $wallet->load('vendor:id,store_name');
        $transactions = WalletTransaction::query()->where('wallet_id', $wallet->id)->latest()->limit(50)->get();
        return response()->json(['success' => true, 'data' => new AdminWalletResource($wallet), 'transactions' => AdminWalletTransactionResource::collection($transactions)]);
    }
}
