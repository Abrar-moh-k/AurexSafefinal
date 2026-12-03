<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Models\CustomerDevice;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DeviceController extends Controller
{
    public function upsert(Request $request): JsonResponse
    {
        $data = $request->validate(['platform' => ['required', 'in:android,ios,web'], 'push_token' => ['required', 'string', 'max:500']]);
        $existing = CustomerDevice::query()->where('push_token', $data['push_token'])->first();
        abort_if($existing !== null && (int) $existing->customer_id !== (int) $request->user()->id, 409, 'هذا الجهاز مسجل لحساب آخر.');
        $device = CustomerDevice::query()->updateOrCreate(['push_token' => $data['push_token']], ['customer_id' => $request->user()->id, 'platform' => $data['platform'], 'last_seen_at' => now(), 'revoked_at' => null]);
        return response()->json(['success' => true, 'data' => ['id' => $device->id, 'platform' => $device->platform, 'last_seen_at' => $device->last_seen_at?->toIso8601String()], 'message' => 'تم تسجيل الجهاز للإشعارات']);
    }

    /**
     * Revoke by push token.
     *
     * The client cannot always know the numeric device id (it only sees the
     * token handed out by FCM), and on logout the token still needs to be
     * disabled server-side before it is deleted locally — otherwise the
     * backend keeps pushing to a dead endpoint. Scoped to the caller's own
     * rows, so one account can never revoke another account's device.
     */
    public function revokeByToken(Request $request): JsonResponse
    {
        $data = $request->validate(['push_token' => ['required', 'string', 'max:500']]);
        $device = CustomerDevice::query()
            ->where('push_token', $data['push_token'])
            ->where('customer_id', $request->user()->id)
            ->first();
        if ($device === null) {
            return response()->json(['success' => true, 'data' => null, 'message' => 'لا يوجد جهاز مسجل بهذا الرمز'], 200);
        }
        $device->update(['revoked_at' => now()]);
        return response()->json(['success' => true, 'data' => null, 'message' => 'تم إيقاف إشعارات الجهاز']);
    }

    public function revoke(Request $request, CustomerDevice $device): JsonResponse
    {
        abort_unless((int) $device->customer_id === (int) $request->user()->id, 404);
        $device->update(['revoked_at' => now()]);
        return response()->json(['success' => true, 'data' => null, 'message' => 'تم إيقاف إشعارات الجهاز']);
    }
}
