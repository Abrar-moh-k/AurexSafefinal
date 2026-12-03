<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryProof;
use App\Models\DeliveryStatusLog;
use App\Models\Order;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Http\UploadedFile;
use Symfony\Component\HttpFoundation\Response;

class DeliveryProofService
{
    public function __construct(
        private readonly DeliveryEarningsService $earnings,
        private readonly DeliveryRewardService $rewards,
        private readonly DeliveryNotificationService $notifications,
        private readonly DeliveryOrderGuard $orderGuard,
    ) {}

    /**
     * Confirm delivery via 4-digit OTP with brute-force lockout and exactly-once
     * proof creation, earning settlement, reward progression, and notifications.
     *
     * @return array{ok:bool, status_code:int, message:string, delivery?:Delivery, meta?:array}
     */
    public function confirmWithOtp(Delivery $delivery, string $otp, int $actorUserId, array $details = [], ?UploadedFile $image = null): array
    {
        $storedPath = null;
        try {
            return DB::transaction(function () use ($delivery, $otp, $actorUserId, $details, $image, &$storedPath): array {
                // Order -> delivery is the same lock order as cancellation and
                // dispatch. Never trust the route-bound model's current state.
                $order = Order::query()->lockForUpdate()->find($delivery->order_id);
                $locked = Delivery::query()->lockForUpdate()->findOrFail($delivery->id);
                if ($order === null || (int) $locked->order_id !== (int) $order->id) {
                    return ['ok' => false, 'status_code' => Response::HTTP_CONFLICT, 'message' => 'مرجع الطلب تغير ويتطلب مراجعة.'];
                }
                if ((int) ($locked->driver?->user_id ?? 0) !== $actorUserId) {
                    return ['ok' => false, 'status_code' => Response::HTTP_FORBIDDEN, 'message' => 'هذه التوصيلة غير مسندة إليك.'];
                }
                if ($locked->isOtpLocked()) {
                    return [
                        'ok' => false,
                        'status_code' => Response::HTTP_TOO_MANY_REQUESTS,
                        'message' => 'تم إيقاف المحاولة مؤقتًا بعد عدة أرقام خاطئة. أعد المحاولة بعد قليل.',
                        'meta' => ['code' => 'otp_locked', 'locked_until' => $locked->delivery_otp_locked_until?->toIso8601String()],
                    ];
                }
                if ($locked->status !== 'arrived' || $locked->delivery_otp_hash === null
                    || $locked->delivery_otp_expires_at === null || $locked->delivery_otp_expires_at->isPast()) {
                    return ['ok' => false, 'status_code' => Response::HTTP_UNPROCESSABLE_ENTITY, 'message' => 'رمز التسليم منتهي أو غير مطلوب في هذه المرحلة.'];
                }
                if (!$this->orderGuard->mayProceed($order)) {
                    return ['ok' => false, 'status_code' => Response::HTTP_CONFLICT,
                        'message' => 'لا يمكن تأكيد تسليم الطلب؛ حالته أو مصادر مخزونه أو متاجره تتطلب مراجعة.'];
                }
                if (!Hash::check($otp, $locked->delivery_otp_hash)) {
                    $attempts = (int) $locked->delivery_otp_attempts + 1;
                    $lock = $attempts >= Delivery::OTP_MAX_ATTEMPTS;
                    $locked->forceFill([
                        'delivery_otp_attempts' => $attempts,
                        'delivery_otp_locked_until' => $lock ? now()->addMinutes(15) : null,
                    ])->save();
                    DeliveryStatusLog::create([
                        'delivery_id' => $locked->id,
                        'actor_user_id' => $actorUserId,
                        'from_status' => $locked->status,
                        'to_status' => $locked->status,
                        'note' => 'محاولة OTP خاطئة رقم ' . $attempts,
                    ]);
                    return [
                        'ok' => false,
                        'status_code' => $lock ? Response::HTTP_TOO_MANY_REQUESTS : Response::HTTP_UNPROCESSABLE_ENTITY,
                        'message' => $lock ? 'تم قفل تأكيد التسليم 15 دقيقة بعد تكرار أرقام خاطئة.'
                            : 'رمز التسليم غير صحيح. المحاولات المتبقية: ' . max(Delivery::OTP_MAX_ATTEMPTS - $attempts, 0),
                        'meta' => ['attempts' => $attempts, 'remaining_attempts' => max(Delivery::OTP_MAX_ATTEMPTS - $attempts, 0)],
                    ];
                }
                // Never replace a pre-existing proof whose history is ambiguous.
                if ($locked->proof()->exists()) {
                    return ['ok' => false, 'status_code' => Response::HTTP_CONFLICT, 'message' => 'يوجد إثبات سابق لهذه التوصيلة ويتطلب مراجعة الإدارة.'];
                }
                if ($image !== null) {
                    $storedPath = $image->store('delivery/proofs/' . $locked->id, 'local');
                    if ($storedPath === false) {
                        throw new \RuntimeException('Failed to store delivery proof image privately.');
                    }
                }
                $locked->update([
                    'status' => 'delivered',
                    'delivered_at' => now(),
                    'delivery_otp_hash' => null,
                    'delivery_otp_attempts' => 0,
                    'delivery_otp_locked_until' => null,
                ]);

                // The locked order was checked above and cannot have been
                // cancelled or restored by another transaction in between.
                if ($order->status !== 'delivered') {
                    $earnedPoints = $order->reward_points_granted_at === null ? (int) ($order->total * 0.1) : 0;

                    $orderUpdates = [
                        'status' => 'delivered',
                        'delivered_at' => now(),
                    ];
                    if ($order->reward_points_granted_at === null) {
                        $orderUpdates['reward_points_earned'] = $earnedPoints;
                        $orderUpdates['reward_points_granted_at'] = now();
                    }
                    $order->update($orderUpdates);

                    if ($order->customer_id !== null) {
                        if ($earnedPoints > 0) {
                            $customer = DB::table('users')->where('id', $order->customer_id)->first();
                            if ($customer && property_exists($customer, 'reward_points')) {
                                DB::table('users')->where('id', $order->customer_id)->increment('reward_points', $earnedPoints);
                            }
                        }

                        DB::table('customer_notifications')->insert([
                            'customer_id' => $order->customer_id,
                            'order_id' => $order->id,
                            'title' => 'تم تسليم الطلب',
                            'body' => 'تم تأكيد تسليم طلبك ' . $order->order_number . ' بنجاح وإضافة نقاط المكافأة.',
                            'type' => 'order',
                            'created_at' => now(),
                            'updated_at' => now(),
                        ]);
                    }
                }

                $locked->statusLogs()->create([
                    'actor_user_id' => $actorUserId,
                    'from_status' => 'arrived',
                    'to_status' => 'delivered',
                    'note' => 'تم التحقق عبر OTP ومنح المكافأة.',
                ]);

                DeliveryProof::firstOrCreate(
                    ['delivery_id' => $locked->id],
                    [
                        'verified_by_user_id' => $actorUserId,
                        'method' => 'otp',
                        'verified_at' => now(),
                        'recipient_name' => $details['recipient_name'] ?? null,
                        'notes' => $details['notes'] ?? null,
                        'signature_data' => $details['signature_data'] ?? null,
                        'latitude' => $details['latitude'] ?? null,
                        'longitude' => $details['longitude'] ?? null,
                        'proof_image_path' => $storedPath,
                    ],
                );

                $earning = $this->earnings->recordForCompletedDelivery($locked);
                $driver = $locked->driver;
                if ($driver !== null) {
                    $this->rewards->recordCompletedDelivery($driver);
                    $this->notifications->notifyDriver(
                        $driver,
                        'payout',
                        'تم تسجيل مستحقات التوصيل',
                        'تم إتمام الطلب ' . ($order?->order_number ?? ('#' . $locked->id))
                            . ' وتسجيل استحقاق بقيمة ' . number_format($earning->resolvedNetAmount(), 2) . ' ر.س.',
                        'delivery',
                        $locked->id,
                    );
                }

                return [
                    'ok' => true,
                    'status_code' => Response::HTTP_OK,
                    'message' => 'تم تأكيد التسليم بنجاح.',
                    'delivery' => $locked->fresh()->load(['order.customer', 'order.items', 'driver.user', 'vendor.user', 'proof', 'statusLogs']),
                ];
            });
        } catch (\Throwable $exception) {
            // Filesystems do not participate in database transactions.
            if (is_string($storedPath)) {
                Storage::disk('local')->delete($storedPath);
            }
            throw $exception;
        }
    }

}
