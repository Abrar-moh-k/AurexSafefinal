<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\SystemSetting;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminSettingsController extends Controller
{
    public function index(): JsonResponse
    {
        $this->ensureDefaults();
        return response()->json(['success' => true, 'data' => ['settings' => SystemSetting::query()->orderBy('group')->orderBy('id')->get()->map(fn (SystemSetting $setting): array => $this->map($setting))->values()->all()]]);
    }

    public function update(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['settings' => ['required', 'array'], 'settings.*' => ['nullable']]);
        $this->ensureDefaults();
        $this->assertWeights($data['settings']);
        $allowed = SystemSetting::query()->pluck('type', 'key');
        $changed = [];
        DB::transaction(function () use ($data, $allowed, &$changed): void {
            foreach ($data['settings'] as $key => $value) {
                if (!$allowed->has($key)) abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'إعداد غير معروف: ' . $key);
                $type = (string) $allowed->get($key);
                $normalized = $this->normalize($value, $type);
                SystemSetting::query()->where('key', $key)->update(['value' => $normalized, 'updated_at' => now()]);
                $changed[] = $key;
            }
        });
        $activityLogger->record($request, 'admin.settings.updated', null, 'تم تحديث إعدادات النظام.', ['keys' => $changed]);
        return response()->json(['success' => true, 'message' => 'تم تحديث إعدادات النظام.', 'data' => ['settings' => SystemSetting::query()->orderBy('group')->orderBy('id')->get()->map(fn (SystemSetting $setting): array => $this->map($setting))->values()->all()]]);
    }

    private function ensureDefaults(): void
    {
        foreach ([
            ['key' => 'site_name', 'value' => 'AurexSafe', 'type' => 'string', 'group' => 'general', 'label' => 'اسم المنصة'],
            ['key' => 'site_tagline', 'value' => 'منصة المنتجات والخدمات التقنية الآمنة', 'type' => 'string', 'group' => 'general', 'label' => 'وصف المنصة'],
            ['key' => 'support_email', 'value' => 'support@aurexsafe.test', 'type' => 'string', 'group' => 'support', 'label' => 'بريد الدعم'],
            ['key' => 'support_phone', 'value' => '', 'type' => 'string', 'group' => 'support', 'label' => 'هاتف الدعم'],
            ['key' => 'default_currency', 'value' => 'SAR', 'type' => 'string', 'group' => 'commerce', 'label' => 'العملة الافتراضية'],
            ['key' => 'maintenance_mode', 'value' => 'false', 'type' => 'boolean', 'group' => 'system', 'label' => 'وضع الصيانة'],
            ['key' => 'orders_enabled', 'value' => 'true', 'type' => 'boolean', 'group' => 'commerce', 'label' => 'تفعيل طلبات المنتجات'],
            ['key' => 'services_enabled', 'value' => 'true', 'type' => 'boolean', 'group' => 'commerce', 'label' => 'تفعيل طلبات الخدمات'],
            // Hybrid courier matching engine configuration.
            ['key' => 'matching_weight_eta', 'value' => '35', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن وقت الوصول ETA'],
            ['key' => 'matching_weight_rating', 'value' => '25', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن تقييم العملاء'],
            ['key' => 'matching_weight_completion', 'value' => '15', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن الإكمال والموثوقية'],
            ['key' => 'matching_weight_acceptance', 'value' => '10', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن سلوك القبول'],
            ['key' => 'matching_weight_workload', 'value' => '10', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن حجم العمل الحالي'],
            ['key' => 'matching_weight_gps', 'value' => '5', 'type' => 'number', 'group' => 'matching', 'label' => 'وزن موثوقية GPS'],
            ['key' => 'matching_offer_minutes', 'value' => '5', 'type' => 'number', 'group' => 'matching', 'label' => 'مدة صلاحية العرض (دقيقة)'],
            ['key' => 'matching_max_attempts', 'value' => '5', 'type' => 'number', 'group' => 'matching', 'label' => 'عدد محاولات المطابقة'],
            ['key' => 'matching_gps_validity_minutes', 'value' => '10', 'type' => 'number', 'group' => 'matching', 'label' => 'صلاحية موقع GPS (دقيقة)'],
            ['key' => 'matching_min_score', 'value' => '0', 'type' => 'number', 'group' => 'matching', 'label' => 'الحد الأدنى لدرجة المطابقة'],
            ['key' => 'matching_coverage_km', 'value' => '50', 'type' => 'number', 'group' => 'matching', 'label' => 'نطاق التغطية (كم)'],
            ['key' => 'matching_max_active_deliveries', 'value' => '3', 'type' => 'number', 'group' => 'matching', 'label' => 'الحد الأقصى للتوصيات النشطة'],
        ] as $setting) {
            SystemSetting::query()->firstOrCreate(['key' => $setting['key']], $setting);
        }
    }

    private function map(SystemSetting $setting): array
    {
        $value = $setting->value;
        if ($setting->type === 'boolean') $value = $value === 'true' || $value === '1';
        return ['id' => $setting->id, 'key' => $setting->key, 'label' => $setting->label, 'group' => $setting->group, 'type' => $setting->type, 'value' => $value];
    }

    private function normalize(mixed $value, string $type): string
    {
        if ($type === 'boolean') return filter_var($value, FILTER_VALIDATE_BOOLEAN) ? 'true' : 'false';
        return trim((string) $value);
    }

    /** The six matching weights must stay positive and sum to exactly 100%. */
    private function assertWeights(array $settings): void
    {
        $keys = [
            'matching_weight_eta',
            'matching_weight_rating',
            'matching_weight_completion',
            'matching_weight_acceptance',
            'matching_weight_workload',
            'matching_weight_gps',
        ];

        $stored = SystemSetting::query()->whereIn('key', $keys)->pluck('value', 'key');
        $sum = 0.0;
        foreach ($keys as $key) {
            $value = array_key_exists($key, $settings) && is_numeric($settings[$key])
                ? (float) $settings[$key]
                : (float) ($stored->get($key) ?? 0);
            if ($value < 0) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'الأوزان يجب أن تكون غير سالبة.');
            }
            $sum += $value;
        }
        if (abs($sum - 100.0) > 0.001) {
            abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'مجموع أوزان خوارزمية الإسناد يجب أن يساوي 100%.');
        }
    }
}
