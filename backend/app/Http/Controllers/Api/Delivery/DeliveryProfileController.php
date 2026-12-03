<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\DeliveryDeviceToken;
use App\Models\DeliveryDriver;
use App\Models\DeliverySupportTicket;
use App\Services\Delivery\DeliveryNotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class DeliveryProfileController extends Controller
{
    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    public function update(Request $request): JsonResponse
    {
        $user = $request->user();
        $driver = $this->driver($request);

        $data = $request->validate([
            'name' => ['sometimes', 'string', 'min:2', 'max:120'],
            'email' => ['sometimes', 'email:rfc', 'max:255', Rule::unique('users', 'email')->ignore($user->id)],
            'phone' => ['sometimes', 'string', 'min:7', 'max:30', 'regex:/^[0-9+()\-\s]+$/', Rule::unique('users', 'phone')->ignore($user->id)],
            'city' => ['sometimes', 'nullable', 'string', 'max:120'],
            'area' => ['sometimes', 'nullable', 'string', 'max:120'],
        ]);

        $emailChanged = isset($data['email']) && strtolower(trim($data['email'])) !== strtolower((string) $user->email);
        $phoneChanged = isset($data['phone']) && trim($data['phone']) !== (string) $user->phone;
        $identityChanged = $emailChanged || $phoneChanged;

        if ($identityChanged) {
            $request->validate(['current_password' => ['required', 'string']]);
            if (!Hash::check((string) $request->input('current_password'), $user->password)) {
                throw ValidationException::withMessages(['current_password' => 'كلمة المرور الحالية غير صحيحة.']);
            }
        }

        DB::transaction(function () use ($user, $driver, $data, $identityChanged, $emailChanged, $phoneChanged): void {
            $userUpdates = array_intersect_key($data, array_flip(['name', 'email', 'phone']));
            if (isset($userUpdates['email'])) {
                $userUpdates['email'] = strtolower(trim((string) $userUpdates['email']));
                if ($emailChanged) $userUpdates['email_verified_at'] = null;
            }
            if (isset($userUpdates['phone'])) {
                $userUpdates['phone'] = trim((string) $userUpdates['phone']);
                if ($phoneChanged) $userUpdates['phone_verified_at'] = null;
            }
            if ($userUpdates !== []) {
                // The payload is already whitelisted above; verification fields
                // are intentionally not mass assignable on the public User model.
                $user->forceFill($userUpdates)->save();
            }

            $driverUpdates = array_intersect_key($data, array_flip(['city', 'area']));
            if ($driverUpdates !== []) {
                $driver->update($driverUpdates);
            }

            if ($identityChanged) {
                $current = $user->currentAccessToken();
                $currentId = $current !== null && method_exists($current, 'getKey') ? $current->getKey() : null;
                $user->tokens()->when($currentId !== null, fn ($query) => $query->where('id', '!=', $currentId))->delete();
            }
        });

        return response()->json([
            'success' => true,
            'message' => $identityChanged
                ? 'تم تحديث البيانات وإنهاء الجلسات الأخرى. يلزم التحقق من بيانات الاتصال الجديدة.'
                : 'تم تحديث البيانات بنجاح.',
            'requires_reverification' => $identityChanged,
            'user' => new UserResource($user->fresh()->load('deliveryDriver')),
            'driver' => $driver->fresh(),
        ]);
    }

    public function updateVehicle(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'vehicle_type' => ['required', 'string', 'in:motorcycle,car,van,bicycle,truck'],
            'vehicle_number' => ['required', 'string', 'min:2', 'max:80'],
            'vehicle_make' => ['nullable', 'string', 'max:80'],
            'vehicle_model' => ['nullable', 'string', 'max:80'],
            'vehicle_year' => ['nullable', 'integer', 'between:1980,' . (int) date('Y')],
            'vehicle_color' => ['nullable', 'string', 'max:40'],
            'payout_method' => ['nullable', 'string', 'in:bank_transfer,wallet,cash_pickup'],
            'payout_account' => ['nullable', 'string', 'max:120'],
        ]);

        $identity = is_array($driver->identity_data) ? $driver->identity_data : [];

        foreach (['vehicle_make', 'vehicle_model', 'vehicle_year', 'vehicle_color'] as $field) {
            if (array_key_exists($field, $data) && $data[$field] !== null && $data[$field] !== '') {
                $identity[$field] = $data[$field];
            }
        }

        if (!empty($data['payout_method'])) {
            $identity['payout_method'] = $data['payout_method'];
        }
        if (!empty($data['payout_account'])) {
            $masked = str_repeat('*', max(strlen($data['payout_account']) - 4, 0)) . substr($data['payout_account'], -4);
            $identity['payout_account_masked'] = $masked;
        }

        $driver->update([
            'vehicle_type' => $data['vehicle_type'],
            'vehicle_number' => $data['vehicle_number'],
            'identity_data' => $identity,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث بيانات المركبة. أي تغيير في نوعها يستلزم مراجعة الإدارة للوثائق.',
            'data' => [
                'vehicle_type' => $driver->vehicle_type,
                'vehicle_number' => $driver->vehicle_number,
                'vehicle_make' => $identity['vehicle_make'] ?? null,
                'vehicle_model' => $identity['vehicle_model'] ?? null,
                'vehicle_year' => $identity['vehicle_year'] ?? null,
                'vehicle_color' => $identity['vehicle_color'] ?? null,
                'payout_method' => $identity['payout_method'] ?? null,
                'payout_account_masked' => $identity['payout_account_masked'] ?? null,
            ],
        ]);
    }

    public function changePassword(Request $request): JsonResponse
    {
        $user = $request->user();

        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'string', 'min:8', 'confirmed', 'different:current_password'],
        ]);

        if (!Hash::check($data['current_password'], $user->password)) {
            throw ValidationException::withMessages(['current_password' => 'كلمة المرور الحالية غير صحيحة.']);
        }

        $user->forceFill(['password' => $data['password']])->save();
        $current = $user->currentAccessToken();
        $currentId = $current instanceof \Illuminate\Database\Eloquent\Model ? $current->getKey() : null;
        $user->tokens()->when($currentId !== null, fn ($query) => $query->where('id', '!=', $currentId))->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم تغيير كلمة المرور وإنهاء بقية الجلسات.',
        ]);
    }

    public function registerDevice(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'device_name' => ['required', 'string', 'max:120'],
            'platform' => ['required', 'string', 'in:android,ios,web'],
            'fcm_token' => ['nullable', 'string', 'max:512'],
            'device_token' => ['nullable', 'string', 'max:512'],
        ]);

        $token = $request->user()->currentAccessToken();
        // Stateful/first-party Sanctum sessions can use a transient token,
        // rather than an Eloquent-backed personal access token.
        if ($token instanceof \Illuminate\Database\Eloquent\Model) {
            $token->forceFill(['name' => mb_substr($data['device_name'], 0, 255)])->save();
        }

        $pushToken = $data['fcm_token'] ?? $data['device_token'] ?? null;
        if ($pushToken !== null && trim($pushToken) !== '') {
            DeliveryDeviceToken::updateOrCreate(
                [
                    'delivery_driver_id' => $driver->id,
                    'device_token' => trim($pushToken),
                ],
                [
                    'platform' => $data['platform'],
                    'device_name' => $data['device_name'],
                    'last_seen_at' => now(),
                ],
            );
        }

        return response()->json([
            'success' => true,
            'message' => 'تم ربط الجهاز بالجلسة وتحديث إعدادات الإشعارات.',
            'data' => ['device_name' => $data['device_name'], 'platform' => $data['platform']],
        ]);
    }

    public function requestClosure(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'reason' => ['required', 'string', 'min:5', 'max:1000'],
        ]);

        $activeDeliveries = $driver->deliveries()
            ->whereIn('status', ['assigned', 'accepted', 'picking_up', 'picked_up', 'out_for_delivery', 'arrived'])
            ->count();

        if ($activeDeliveries > 0) {
            return response()->json([
                'success' => false,
                'message' => 'لا يمكن إرسال طلب إغلاق الحساب أثناء وجود توصيلات نشطة مسندة إليك.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $ticket = DeliverySupportTicket::create([
            'delivery_driver_id' => $driver->id,
            'ticket_number' => 'DT-CLOSE-' . now()->format('Ymd') . '-' . Str::upper(Str::random(4)),
            'category' => 'account',
            'subject' => 'طلب إغلاق حساب مندوب وتسوية المستحقات',
            'description' => $data['reason'],
            'priority' => 'high',
            'status' => 'open',
        ]);

        $this->notifications->notifyAdmins(
            'delivery_account_closure',
            'طلب إغلاق حساب مندوب',
            "المندوب {$request->user()->name} قدّم طلب إغلاق حساب ({$ticket->ticket_number}).",
            'delivery_support_ticket',
            $ticket->id,
        );

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل طلب إغلاق الحساب للمراجعة المالية والقانونية.',
            'data' => ['ticket_number' => $ticket->ticket_number],
        ], Response::HTTP_CREATED);
    }

    public function status(Request $request): JsonResponse
    {
        $user = $request->user()->load('deliveryDriver.documents');
        $driver = $user->deliveryDriver;
        $uploadedTypes = $driver !== null ? $driver->documents->pluck('document_type')->all() : [];
        $requiredTypes = ['national_id', 'driver_license', 'vehicle_registration', 'vehicle_insurance'];
        $missingDocs = array_values(array_diff($requiredTypes, $uploadedTypes));

        return response()->json([
            'success' => true,
            'data' => [
                'user_status' => $user->status,
                'driver_status' => $driver?->status,
                'application_number' => $driver?->application_number ?? ('DRV-' . ($driver?->id ?? $user->id)),
                'submitted_at' => $driver?->created_at?->toIso8601String(),
                'reason' => $user->status_reason,
                'changed_at' => $user->status_changed_at?->toIso8601String(),
                'documents_required' => $driver !== null && $missingDocs !== [],
                'missing_documents' => $missingDocs,
            ],
        ]);
    }

    public function logoutAll(Request $request): JsonResponse
    {
        $request->user()->tokens()->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم إنهاء جميع الجلسات على كل الأجهزة.',
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');

        return $driver;
    }
}
