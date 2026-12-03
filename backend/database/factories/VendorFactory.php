<?php

namespace Database\Factories;

use App\Models\Vendor;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/**
 * @extends Factory<Vendor>
 */
class VendorFactory extends Factory
{
    protected $model = Vendor::class;

    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'store_name' => fake()->company(),
            'store_description' => fake()->sentence(),
            'business_type' => 'company',
            'status' => 'active',
            'onboarding_status' => 'active',
            'completion_percentage' => 100,
            'store_slug' => Str::slug(fake()->company()),
            'city' => 'صنعاء',
            'region' => 'أمانة العاصمة',
            'country' => 'YE',
        ];
    }
}
