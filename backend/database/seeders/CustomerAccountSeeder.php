<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;

class CustomerAccountSeeder extends Seeder
{
    public function run(): void
    {
        if (!Schema::hasTable('users')) {
            return;
        }

        $email = 'Customer@aurexsafe.test';
        $columns = Schema::getColumnListing('users');

        $payload = [
            'password' => Hash::make('12345678'),
        ];

        if (in_array('name', $columns, true)) {
            $payload['name'] = 'Customer Account';
        }
        if (in_array('full_name', $columns, true) && empty($payload['full_name'])) {
            $payload['full_name'] = 'Customer Account';
        }
        if (in_array('email_verified_at', $columns, true)) {
            $payload['email_verified_at'] = now();
        }
        if (in_array('role', $columns, true)) {
            $payload['role'] = 'customer';
        } elseif (in_array('type', $columns, true)) {
            $payload['type'] = 'customer';
        } elseif (in_array('user_type', $columns, true)) {
            $payload['user_type'] = 'customer';
        }
        if (in_array('is_active', $columns, true)) {
            $payload['is_active'] = true;
        } elseif (in_array('status', $columns, true)) {
            $payload['status'] = 'active';
        }
        if (in_array('updated_at', $columns, true)) {
            $payload['updated_at'] = now();
        }

        $existing = DB::table('users')->whereRaw('LOWER(email) = ?', [strtolower($email)])->first();

        if ($existing) {
            DB::table('users')
                ->where('id', $existing->id)
                ->update($payload);
        } else {
            $payload['email'] = $email;
            if (in_array('created_at', $columns, true)) {
                $payload['created_at'] = now();
            }
            DB::table('users')->insert($payload);
        }
    }
}