<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Models\CustomerContactVerification;
use App\Notifications\ContactVerificationCodeNotification;
use App\Services\SmsGateway;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Notification;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;
use Throwable;

/**
 * Email / phone change requires proof of ownership.
 *
 * A customer cannot silently move their account to an address they do not own:
 * the request stores a hashed code, the code is actually delivered through the
 * configured channel, the account value changes only after the code is
 * verified, and every other session is revoked on success.
 *
 * The previous implementation generated a code but never sent it, so the flow
 * could never be completed. Delivery failures are now surfaced honestly
 * (503 + `channel_unavailable`) instead of a fake success message.
 */
class ContactVerificationController extends Controller
{
    private const MAX_ATTEMPTS = 5;

    public function __construct(private readonly SmsGateway $sms)
    {
    }

    public function request(Request $request): JsonResponse
    {
        $user = $request->user();

        $data = $request->validate([
            'channel' => ['required', 'string', 'in:email,phone'],
            'value' => ['required', 'string', 'max:255'],
            'password' => ['required', 'string'],
        ]);

        if (!Hash::check($data['password'], $user->password)) {
            throw ValidationException::withMessages(['password' => 'كلمة المرور غير صحيحة.']);
        }

        $value = trim($data['value']);

        if ($data['channel'] === 'email') {
            $request->validate(['value' => ['email:rfc', Rule::unique('users', 'email')->ignore($user->id)]]);
            $value = mb_strtolower($value);
        } else {
            $request->validate(['value' => ['regex:/^[0-9+()\-\s]+$/', 'min:7', 'max:30', Rule::unique('users', 'phone')->ignore($user->id)]]);
        }

        if ($data['channel'] === 'phone' && !$this->sms->isConfigured()) {
            return response()->json([
                'success' => false,
                'code' => 'channel_unavailable',
                'message' => 'تغيير رقم الهاتف يتطلب إرسال رمز تحقق عبر الرسائل النصية، ولم يتم تهيئة مزود الرسائل على الخادم بعد. استخدم البريد الإلكتروني أو تواصل مع الدعم.',
            ], Response::HTTP_SERVICE_UNAVAILABLE);
        }

        $code = (string) random_int(100000, 999999);

        CustomerContactVerification::query()
            ->where('user_id', $user->id)
            ->where('channel', $data['channel'])
            ->whereNull('verified_at')
            ->delete();

        $verification = CustomerContactVerification::create([
            'user_id' => $user->id,
            'channel' => $data['channel'],
            'new_value' => $value,
            'code_hash' => Hash::make($code),
            'expires_at' => now()->addMinutes(15),
        ]);

        try {
            if ($data['channel'] === 'email') {
                Notification::route('mail', $value)
                    ->notify(new ContactVerificationCodeNotification($code, 'email'));
            } else {
                $this->sms->send($value, "رمز التحقق لتغيير رقم هاتفك في AurexSafe هو: {$code}. صالح لمدة 15 دقيقة.");
            }
        } catch (Throwable $exception) {
            // Never keep a pending verification that the customer cannot confirm.
            $verification->delete();
            Log::warning('Contact verification delivery failed', [
                'user_id' => $user->id,
                'channel' => $data['channel'],
                'error' => $exception->getMessage(),
            ]);

            return response()->json([
                'success' => false,
                'code' => 'delivery_failed',
                'message' => 'تعذر إرسال رمز التحقق حاليًا. تحقق من البيانات أو حاول لاحقًا.',
            ], Response::HTTP_SERVICE_UNAVAILABLE);
        }

        $response = [
            'success' => true,
            'message' => $data['channel'] === 'email'
                ? 'تم إرسال رمز التحقق إلى بريدك الجديد.'
                : 'تم إرسال رمز التحقق إلى رقمك الجديد.',
            'data' => [
                'channel' => $data['channel'],
                'value_masked' => $data['channel'] === 'email'
                    ? $this->maskEmail($value)
                    : $this->sms->mask($value),
                'expires_at' => $verification->expires_at?->toIso8601String(),
                'max_attempts' => self::MAX_ATTEMPTS,
            ],
        ];

        // Testing environment only: makes the flow assertable without a real
        // mailer/SMS provider.
        if (app()->environment('testing')) {
            $response['debug_code'] = $code;
        }

        return response()->json($response);
    }

    public function confirm(Request $request): JsonResponse
    {
        $user = $request->user();

        $data = $request->validate([
            'channel' => ['required', 'string', 'in:email,phone'],
            'code' => ['required', 'digits:6'],
        ]);

        $verification = CustomerContactVerification::query()
            ->where('user_id', $user->id)
            ->where('channel', $data['channel'])
            ->whereNull('verified_at')
            ->latest('id')
            ->first();

        if ($verification === null || $verification->expires_at->isPast()) {
            return response()->json([
                'success' => false,
                'code' => 'code_expired',
                'message' => 'انتهت صلاحية رمز التحقق. اطلب رمزًا جديدًا.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        if ($verification->attempts >= self::MAX_ATTEMPTS) {
            return response()->json([
                'success' => false,
                'message' => 'تم تجاوز عدد المحاولات. اطلب رمزًا جديدًا.',
                'code' => 'too_many_attempts',
            ], Response::HTTP_TOO_MANY_REQUESTS);
        }

        if (!Hash::check($data['code'], $verification->code_hash)) {
            $verification->increment('attempts');

            return response()->json([
                'success' => false,
                'code' => 'invalid_code',
                'message' => 'رمز التحقق غير صحيح.',
                'remaining_attempts' => max(self::MAX_ATTEMPTS - (int) $verification->attempts, 0),
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        // Re-check uniqueness at confirmation time: another account may have
        // claimed the value between request and confirm.
        $taken = \App\Models\User::query()
            ->where($data['channel'], $verification->new_value)
            ->where('id', '!=', $user->id)
            ->exists();

        if ($taken) {
            $verification->delete();

            return response()->json([
                'success' => false,
                'code' => 'value_taken',
                'message' => 'هذه القيمة مستخدمة بالفعل في حساب آخر.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $verification->update(['verified_at' => now()]);

        $updates = $data['channel'] === 'email'
            ? ['email' => $verification->new_value, 'email_verified_at' => now()]
            : ['phone' => $verification->new_value, 'phone_verified_at' => now()];
        $user->forceFill($updates)->save();

        $currentId = $user->currentAccessToken()?->getKey();
        $revoked = $user->tokens()
            ->when($currentId !== null, static fn ($q) => $q->where('id', '!=', $currentId))
            ->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم التحقق وتحديث بياناتك بنجاح. تم إنهاء الجلسات الأخرى لحماية حسابك.',
            'data' => [
                'channel' => $data['channel'],
                'value' => $verification->new_value,
                'revoked_sessions' => $revoked,
            ],
        ]);
    }

    private function maskEmail(string $email): string
    {
        [$name, $domain] = array_pad(explode('@', $email, 2), 2, '');
        if ($domain === '') {
            return $email;
        }

        $visible = mb_substr($name, 0, 2);

        return $visible . str_repeat('*', max(mb_strlen($name) - 2, 1)) . '@' . $domain;
    }
}
