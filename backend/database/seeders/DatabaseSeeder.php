<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Models\Category;
use App\Models\Faq;
use App\Models\InventoryLocation;
use App\Models\InventoryStock;
use App\Models\Permission;
use App\Models\Product;
use App\Models\Role;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use App\Support\AdminPermissionRegistry;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        // This seeder contains publicly known demonstration accounts. Never
        // create or reset those credentials on a production database.
        if (app()->environment('production')) {
            throw new \RuntimeException('Demo DatabaseSeeder is disabled in production. Provision roles and the first administrator through a reviewed production procedure.');
        }

        // Dynamic marketplace taxonomy (3 sections -> 28 categories -> detail
        // levels). Runs before demo products so legacy category names still map
        // to active nodes.
        $this->call([MarketplaceCategorySeeder::class]);

        $customer = User::updateOrCreate(
            ['email' => 'customer@aurexsafe.test'],
            [
                'name' => 'Abrar Ali',
                'password' => Hash::make('password'),
                'role' => 'customer',
                'status' => 'active',
                'phone' => '771234567',
                'address_governorate' => 'صنعاء',
                'address_city' => 'السبعين',
                'address_district' => 'الزراعة',
                'address_street' => 'شارع 14 أكتوبر',
                'address_details' => 'بجانب مدرسة الوحدة',
            ],
        );

        $vendorUser = User::updateOrCreate(
            ['email' => 'vendor@aurexsafe.test'],
            [
                'name' => 'AurexSafe Vendor',
                'password' => Hash::make('password'),
                'role' => 'vendor',
                'status' => 'active',
            ],
        );

        $admin = User::updateOrCreate(
            ['email' => 'admin@aurexsafe.test'],
            [
                'name' => 'AurexSafe Admin',
                'password' => Hash::make('password'),
                'role' => 'admin',
                'status' => 'active',
            ],
        );

        $deliveryUser = User::updateOrCreate(
            ['email' => 'delivery@aurexsafe.test'],
            [
                'name' => 'AurexSafe Delivery',
                'password' => Hash::make('password'),
                'role' => 'delivery',
                'status' => 'active',
                'phone' => '770000001',
            ],
        );
        if (class_exists(\App\Models\DeliveryDriver::class)) {
            \App\Models\DeliveryDriver::updateOrCreate(
                ['user_id' => $deliveryUser->id],
                ['city' => 'صنعاء', 'area' => 'السبعين', 'vehicle_type' => 'دراجة نارية', 'vehicle_number' => 'TEST-001', 'status' => 'active', 'is_available' => true],
            );
        }

        // RBAC is generated from the single registry (app/Support/AdminPermissionRegistry.php)
        // so routes, the permission matrix, the seeder and Flutter can never drift apart.
        $permissions = collect(AdminPermissionRegistry::all())->mapWithKeys(function (array $data): array {
            $permission = Permission::updateOrCreate(
                ['slug' => $data['slug']],
                ['name' => $data['name'], 'module' => $data['module'], 'description' => $data['name']],
            );
            return [$permission->slug => $permission];
        });

        $roleDefaults = AdminPermissionRegistry::roles();
        foreach ($roleDefaults as $slug => $definition) {
            $role = Role::updateOrCreate(
                ['slug' => $slug],
                [
                    'name' => $definition['name'],
                    'description' => $definition['description'],
                    'status' => 'active',
                ],
            );
            if (($definition['permissions'] ?? []) === '*') {
                $role->permissions()->sync($permissions->pluck('id')->all());
                continue;
            }
            $role->permissions()->sync($permissions->only($definition['permissions'])->pluck('id')->all());
        }
        // Roles removed from the registry are not deleted (they may still be assigned);
        // they are simply no longer seeded. Operators can retire them from the UI.

        $admin->adminRoles()->sync([Role::query()->where('slug', 'super-admin')->value('id')]);

        $vendor = Vendor::updateOrCreate(
            ['user_id' => $vendorUser->id],
            [
                'store_name' => 'SafeTech Store',
                'status' => 'active',
            ],
        );

        $categories = collect([
            ['name' => 'Fire Safety', 'icon' => 'fire_extinguisher', 'sort_order' => 1],
            ['name' => 'PPE', 'icon' => 'health_and_safety', 'sort_order' => 2],
            ['name' => 'CCTV', 'icon' => 'videocam', 'sort_order' => 3],
            ['name' => 'Access Control', 'icon' => 'door_front', 'sort_order' => 4],
            ['name' => 'Alarms', 'icon' => 'notifications_active', 'sort_order' => 5],
            ['name' => 'Security Systems', 'icon' => 'security', 'sort_order' => 6],
            ['name' => 'First Aid', 'icon' => 'medical_services', 'sort_order' => 7],
            ['name' => 'Road Safety', 'icon' => 'traffic', 'sort_order' => 8],
        ])->mapWithKeys(function (array $data): array {
            $category = Category::updateOrCreate(
                ['name' => $data['name']],
                $data + ['status' => 'active'],
            );
            return [$data['name'] => $category];
        });

        $products = [
            ['name' => 'Powder Fire Extinguisher 6kg', 'category' => 'Fire Safety', 'price' => 45, 'rating' => 4.8, 'reviews_count' => 128, 'stock_quantity' => 20, 'sku' => 'FE-ABC-6KG', 'image_url' => 'https://placehold.co/640x420/0F4C81/FFFFFF?text=Fire+Extinguisher', 'specifications' => ['Capacity' => '6 KG', 'Material' => 'Steel', 'Warranty' => '1 Year', 'Brand' => 'SafeTech']],
            ['name' => 'Hikvision Dome Camera 2MP', 'category' => 'CCTV', 'price' => 68, 'rating' => 4.6, 'reviews_count' => 96, 'stock_quantity' => 12, 'sku' => 'HK-DOME-2MP', 'image_url' => 'https://placehold.co/640x420/1B6CA8/FFFFFF?text=CCTV+Camera', 'specifications' => ['Resolution' => '2MP', 'Lens' => '2.8mm', 'Warranty' => '2 Years', 'Brand' => 'Hikvision']],
            ['name' => 'Reflective Safety Vest', 'category' => 'PPE', 'price' => 12, 'rating' => 4.7, 'reviews_count' => 75, 'stock_quantity' => 30, 'sku' => 'PPE-VEST-01', 'image_url' => 'https://placehold.co/640x420/F39C12/FFFFFF?text=Safety+Vest', 'specifications' => ['Size' => 'Universal', 'Material' => 'Reflective Fabric', 'Color' => 'Orange']],
            ['name' => 'Smart Access Keypad', 'category' => 'Access Control', 'price' => 120, 'rating' => 4.5, 'reviews_count' => 48, 'stock_quantity' => 8, 'sku' => 'AC-KEYPAD-01', 'image_url' => 'https://placehold.co/640x420/2C3E50/FFFFFF?text=Access+Control', 'specifications' => ['Connectivity' => 'Wi-Fi', 'Users' => '1000', 'Warranty' => '1 Year']],
            ['name' => 'Wireless Fire Alarm', 'category' => 'Alarms', 'price' => 28, 'rating' => 4.7, 'reviews_count' => 64, 'stock_quantity' => 15, 'sku' => 'AL-WIRELESS-01', 'image_url' => 'https://placehold.co/640x420/E74C3C/FFFFFF?text=Fire+Alarm', 'specifications' => ['Range' => '80m', 'Battery' => 'Included', 'Warranty' => '1 Year']],
        ];

        foreach ($products as $data) {
            DB::transaction(function () use ($vendor, $categories, $data): void {
                // Only newly created demonstration products receive synthetic
                // stock in an explicitly labelled demo location. Existing
                // products/legacy balances are never reset or auto-allocated.
                $product = Product::firstOrCreate(
                    ['vendor_id' => $vendor->id, 'name' => $data['name']],
                    [
                        'category_id' => $categories[$data['category']]->id,
                        'description' => 'Approved AurexSafe safety product.',
                        'price' => $data['price'],
                        'currency' => 'SAR',
                        'image_url' => $data['image_url'],
                        'images' => [$data['image_url']],
                        'specifications' => $data['specifications'],
                        'sku' => $data['sku'],
                        'rating' => $data['rating'],
                        'reviews_count' => $data['reviews_count'],
                        'stock_quantity' => $data['stock_quantity'],
                        'status' => 'approved',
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
                    'available_quantity' => (int) $data['stock_quantity'], 'reserved_quantity' => 0]);
            });
        }

        $services = [
            [
                'name' => 'CCTV Installation Service',
                'category' => 'CCTV',
                'price' => 350,
                'price_unit' => 'per system',
                'rating' => 4.8,
                'image_url' => 'https://placehold.co/640x420/3498DB/FFFFFF?text=CCTV+Installation',
                'images' => [
                    'https://placehold.co/1280x820/3498DB/FFFFFF?text=CCTV+Installation',
                    'https://placehold.co/640x420/0F4C81/FFFFFF?text=Camera+Setup',
                    'https://placehold.co/640x420/27AE60/FFFFFF?text=System+Testing',
                ],
                'inclusions' => ['Site inspection', 'Device installation', 'Cable routing and management', 'System configuration', 'Testing and quality check', 'Warranty support'],
                'coverage_areas' => ['صنعاء', 'عدن', 'تعز'],
                'available_time_slots' => ['10:00 ص', '02:00 م', '04:00 م'],
                'duration_minutes' => 150,
                'warranty_months' => 12,
                'availability_status' => 'available',
            ],
            [
                'name' => 'Fire Extinguisher Maintenance',
                'category' => 'Fire Safety',
                'price' => 15,
                'price_unit' => 'per unit',
                'rating' => 4.7,
                'image_url' => 'https://placehold.co/640x420/27AE60/FFFFFF?text=Maintenance',
                'images' => ['https://placehold.co/1280x820/27AE60/FFFFFF?text=Maintenance'],
                'inclusions' => ['Safety inspection', 'Pressure testing', 'Refill recommendation', 'Maintenance report'],
                'coverage_areas' => ['صنعاء', 'تعز'],
                'available_time_slots' => ['09:00 ص', '01:00 م'],
                'duration_minutes' => 60,
                'warranty_months' => 6,
                'availability_status' => 'available',
            ],
            [
                'name' => 'Safety Inspection & Audit',
                'category' => 'Security Systems',
                'price' => 200,
                'price_unit' => 'per visit',
                'rating' => 4.9,
                'image_url' => 'https://placehold.co/640x420/0F4C81/FFFFFF?text=Safety+Audit',
                'images' => ['https://placehold.co/1280x820/0F4C81/FFFFFF?text=Safety+Audit'],
                'inclusions' => ['Site walkthrough', 'Risk assessment', 'Compliance checklist', 'Final audit report'],
                'coverage_areas' => ['صنعاء', 'عدن', 'تعز', 'إب'],
                'available_time_slots' => ['08:00 ص', '11:00 ص', '03:00 م'],
                'duration_minutes' => 180,
                'warranty_months' => null,
                'availability_status' => 'available',
            ],
        ];

        foreach ($services as $data) {
            Service::updateOrCreate(
                ['vendor_id' => $vendor->id, 'name' => $data['name']],
                [
                    'category_id' => $categories[$data['category']]->id,
                    'description' => 'Approved AurexSafe technical safety service.',
                    'price' => $data['price'],
                    'price_unit' => $data['price_unit'],
                    'currency' => 'SAR',
                    'image_url' => $data['image_url'],
                    'images' => $data['images'],
                    'inclusions' => $data['inclusions'],
                    'coverage_areas' => $data['coverage_areas'],
                    'available_time_slots' => $data['available_time_slots'],
                    'duration_minutes' => $data['duration_minutes'],
                    'warranty_months' => $data['warranty_months'],
                    'availability_status' => $data['availability_status'],
                    'rating' => $data['rating'],
                    'reviews_count' => 64,
                    'status' => 'approved',
                ],
            );
        }

        DB::table('customer_notifications')->updateOrInsert(
            ['customer_id' => $customer->id, 'title' => 'Welcome to AurexSafe'],
            [
                'body' => 'Explore approved safety products and services.',
                'type' => 'system',
                'read_at' => null,
                'updated_at' => now(),
                'created_at' => now(),
            ],
        );

        DB::table('chat_threads')->updateOrInsert(
            ['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'order_id' => null, 'service_request_id' => null],
            [
                'unread_count' => 2,
                'last_message_at' => now(),
                'last_message_preview' => 'مرحبًا بك في AurexSafe',
                'updated_at' => now(),
                'created_at' => now(),
            ],
        );

        Faq::updateOrCreate(
            ['question' => 'كيف أستعيد كلمة المرور؟'],
            ['answer' => 'من شاشة تسجيل الدخول اضغط على نسيت كلمة المرور، ثم أدخل بريدك الإلكتروني واتبع رابط إعادة التعيين.', 'status' => 'active'],
        );
        Faq::updateOrCreate(
            ['question' => 'كيف أطلب خدمة؟'],
            ['answer' => 'افتح تفاصيل الخدمة، اكتب وصف احتياجك واختر الموعد المناسب، ثم أرسل طلب الخدمة لمتابعته من شاشة التتبع.', 'status' => 'active'],
        );
    }
}
