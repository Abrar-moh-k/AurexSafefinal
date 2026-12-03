<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Models\Category;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Product;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class CybersecurityProductSeeder extends Seeder
{
    public function run(): void
    {
        // This optional seeder contains a known demonstration account and
        // fictitious stock. It must never provision data in production.
        if (app()->environment('production')) {
            throw new \RuntimeException('Demo CybersecurityProductSeeder is disabled in production.');
        }

        $category = Category::firstOrCreate(
            ['name' => 'الأمن السيبراني وحماية الشبكات'],
            [
                'icon' => 'shield_lock',
                'description' => 'مفاتيح مصادقة الأجهزة، جدران الحماية المؤسسية، وأنظمة حماية الشبكات والبيانات.',
                'status' => 'active',
                'sort_order' => 10,
            ],
        );

        // Do not silently attach demonstration products to an arbitrary active
        // vendor, or reset an existing account's credentials on re-seeding.
        $vendorUser = User::firstOrCreate(
            ['email' => 'cyber.vendor@aurexsafe.test'],
            [
                'name' => 'AurexSafe Cyber Defense (demo)',
                'role' => 'vendor',
                'status' => 'active',
                'password' => Hash::make('Password@123'),
            ],
        );
        if ($vendorUser->role !== 'vendor') {
            throw new \RuntimeException('The demonstration cyber vendor email belongs to a different role.');
        }

        $vendor = Vendor::firstOrCreate(
            ['user_id' => $vendorUser->id],
            [
                'store_name' => 'AurexSafe Cyber Defense (demo)',
                'store_description' => 'بيانات عرض محلية فقط.',
                'commercial_registration_number' => 'DEMO-CYBER',
                'status' => 'active',
                'approved_at' => now(),
            ],
        );

        $products = [
            [
                'sku' => 'AX-CYB-FIDO2-01',
                'name' => 'مفتاح مصادقة FIDO2 للأمن السيبراني المؤسسي (USB-C / NFC)',
                'description' => 'مفتاح أمان مادي مقاوم للتصيد الاحتيالي يدعم FIDO2 وWebAuthn وOTP لحماية الحسابات الحساسة والخوادم.',
                'price' => 245.00,
                'compare_at_price' => 290.00,
                'stock_quantity' => 60,
                'specifications' => [
                    'البروتوكولات' => 'FIDO2, WebAuthn, U2F, TOTP',
                    'المنافذ' => 'USB-C + NFC',
                    'معيار الحماية' => 'IP68 مقاوم للماء والغبار',
                ],
            ],
            [
                'sku' => 'AX-CYB-UTM-02',
                'name' => 'جدار حماية شبكي موحد Next-Gen UTM Firewall للشركات',
                'description' => 'بوابة أمان شبكي متكاملة مع فحص الحزم العميق IPS/IDS وشبكة VPN مشفرة للمكاتب والفروع.',
                'price' => 2890.00,
                'compare_at_price' => 3200.00,
                'stock_quantity' => 15,
                'specifications' => [
                    'معدل الفحص' => '2.5 Gbps IPS Throughput',
                    'منافذ الشبكة' => '6x Gigabit RJ45 + 2x SFP',
                    'التشفير' => 'IPsec / WireGuard / SSL VPN',
                ],
            ],
            [
                'sku' => 'AX-CYB-HSM-03',
                'name' => 'قرص تخزين خارجي مشفر عتاديًا AES-256 XTS (1TB)',
                'description' => 'وحدة تخزين محمولة مزودة بلوحة مفاتيح PIN مدمجة وتشفير عتادي كامل لحماية النسخ الاحتياطية الحساسة.',
                'price' => 890.00,
                'compare_at_price' => null,
                'stock_quantity' => 25,
                'specifications' => [
                    'السعة' => '1 TB NVMe SSD',
                    'معيار التشفير' => 'AES-256-bit XTS Hardware Encryption',
                    'الأمان' => 'مسح تلقائي عند تجاوز محاولات الدخول الخاطئة',
                ],
            ],
        ];

        foreach ($products as $item) {
            DB::transaction(function () use ($vendor, $category, $item): void {
                // Never reassign an existing SKU, reset its stock, or invent
                // a location for legacy inventory. Only newly created demo
                // products receive a matching, explicitly marked location.
                $product = Product::firstOrCreate(
                    ['sku' => $item['sku']],
                    [
                        'vendor_id' => $vendor->id,
                        'category_id' => $category->id,
                        'name' => $item['name'],
                        'description' => $item['description'],
                        'price' => $item['price'],
                        'compare_at_price' => $item['compare_at_price'],
                        'currency' => 'SAR',
                        'image_url' => 'https://placehold.co/640x480/1E293B/FFFFFF?text=' . urlencode($item['sku']),
                        'images' => ['https://placehold.co/1280x960/1E293B/FFFFFF?text=' . urlencode($item['sku'])],
                        'specifications' => $item['specifications'],
                        'rating' => 4.9,
                        'reviews_count' => 18,
                        'stock_quantity' => $item['stock_quantity'],
                        'status' => 'approved',
                        'approved_at' => now(),
                    ],
                );
                if (!$product->wasRecentlyCreated) return;

                $hasDefault = InventoryLocation::query()->where('vendor_id', $vendor->id)->where('is_default', true)->exists();
                $location = InventoryLocation::firstOrCreate(
                    ['vendor_id' => $vendor->id, 'code' => 'DEMO-SEED'],
                    ['name' => 'Demonstration stock only', 'type' => 'warehouse', 'city' => 'Test',
                        'is_default' => !$hasDefault, 'is_active' => true],
                );
                if (!$location->is_active) throw new \RuntimeException('The demonstration stock location is inactive.');
                InventoryStock::create(['location_id' => $location->id, 'product_id' => $product->id,
                    'available_quantity' => (int) $item['stock_quantity'], 'reserved_quantity' => 0]);
            });
        }
    }
}
