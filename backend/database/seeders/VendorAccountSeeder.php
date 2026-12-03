<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

class VendorAccountSeeder extends Seeder
{
    public function run(): void
    {
        if (!Schema::hasTable('users')) {
            return;
        }

        $email = 'vendor.test@aurexsafe.local';
        $columns = Schema::getColumnListing('users');

        $payload = [
            'password' => Hash::make('12345678'),
        ];

        if (in_array('name', $columns, true)) {
            $payload['name'] = 'Vendor Test Account';
        }
        if (in_array('email_verified_at', $columns, true)) {
            $payload['email_verified_at'] = now();
        }
        if (in_array('role', $columns, true)) {
            $payload['role'] = 'vendor';
        } elseif (in_array('type', $columns, true)) {
            $payload['type'] = 'vendor';
        } elseif (in_array('user_type', $columns, true)) {
            $payload['user_type'] = 'vendor';
        }
        if (in_array('status', $columns, true)) {
            $payload['status'] = 'active';
        } elseif (in_array('is_active', $columns, true)) {
            $payload['is_active'] = true;
        }
        if (in_array('updated_at', $columns, true)) {
            $payload['updated_at'] = now();
        }

        $existing = DB::table('users')
            ->whereRaw('LOWER(email) = ?', [strtolower($email)])
            ->first();

        if ($existing) {
            DB::table('users')
                ->where('id', $existing->id)
                ->update($payload);
            $userId = $existing->id;
        } else {
            $payload['email'] = $email;
            if (in_array('created_at', $columns, true)) {
                $payload['created_at'] = now();
            }
            $userId = DB::table('users')->insertGetId($payload);
        }

        // ربط سجل التاجر تلقائياً إذا وُجد جدول للمتاجر/البائعين مرتبط بـ user_id
        foreach (['vendors', 'vendor_profiles', 'stores'] as $vendorTable) {
            if (!Schema::hasTable($vendorTable)) {
                continue;
            }
            $vCols = Schema::getColumnListing($vendorTable);
            if (!in_array('user_id', $vCols, true)) {
                continue;
            }

            $existingVendor = DB::table($vendorTable)->where('user_id', $userId)->first();
            $vData = [];

            if (in_array('name', $vCols, true)) {
                $vData['name'] = 'Vendor Test Store';
            }
            if (in_array('store_name', $vCols, true)) {
                $vData['store_name'] = 'Vendor Test Store';
            }
            if (in_array('slug', $vCols, true)) {
                $vData['slug'] = 'vendor-test-store-' . $userId;
            }
            if (in_array('email', $vCols, true)) {
                $vData['email'] = $email;
            }
            if (in_array('status', $vCols, true)) {
                $vData['status'] = 'approved';
            } elseif (in_array('is_active', $vCols, true)) {
                $vData['is_active'] = true;
            }
            if (in_array('updated_at', $vCols, true)) {
                $vData['updated_at'] = now();
            }

            if ($existingVendor) {
                DB::table($vendorTable)->where('id', $existingVendor->id)->update($vData);
            } else {
                $vData['user_id'] = $userId;
                if (in_array('created_at', $vCols, true)) {
                    $vData['created_at'] = now();
                }
                DB::table($vendorTable)->insert($vData);
            }
            break;
        }
    }
}