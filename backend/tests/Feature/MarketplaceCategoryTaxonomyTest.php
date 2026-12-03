<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Verifies the dynamic, hierarchical, bilingual marketplace taxonomy and its
 * customer + admin API surface.
 */
class MarketplaceCategoryTaxonomyTest extends TestCase
{
    use RefreshDatabase;

    public function test_seed_creates_three_sections_with_twenty_eight_categories(): void
    {
        $this->seed();

        $sections = Category::query()->where('category_type', Category::TYPE_SECTION)->get();
        $categories = Category::query()->where('category_type', Category::TYPE_CATEGORY)->get();
        $details = Category::query()->where('category_type', Category::TYPE_DETAIL)->get();

        $this->assertCount(3, $sections);
        $this->assertCount(28, $categories);
        $this->assertGreaterThan(0, $details->count());

        // Every category belongs to one of the three sections.
        $sectionIds = $sections->pluck('id')->all();
        foreach ($categories as $category) {
            $this->assertContains($category->parent_id, $sectionIds);
            $this->assertSame(2, (int) $category->level);
        }
        // Every detail belongs to a category.
        $categoryIds = $categories->pluck('id')->all();
        foreach ($details as $detail) {
            $this->assertContains($detail->parent_id, $categoryIds);
            $this->assertSame(3, (int) $detail->level);
        }
    }

    public function test_customer_categories_returns_sections_with_children(): void
    {
        $this->seed();

        $response = $this->getJson('/api/customer/categories')->assertOk();

        $response->assertJsonPath('success', true);
        $this->assertCount(3, $response->json('data'));

        $first = $response->json('data.0');
        $this->assertArrayHasKey('name', $first);
        $this->assertArrayHasKey('name_en', $first);
        $this->assertArrayHasKey('children', $first);
        $this->assertNotEmpty($first['children']);
    }

    public function test_customer_section_detail_returns_children_and_featured(): void
    {
        $this->seed();

        $section = Category::query()->where('category_type', Category::TYPE_SECTION)->firstOrFail();

        $this->getJson('/api/customer/categories/' . $section->id)
            ->assertOk()
            ->assertJsonStructure([
                'success',
                'data' => [
                    'category',
                    'children',
                    'featured_products',
                    'featured_services',
                    'vendors',
                ],
            ]);
    }

    public function test_admin_can_create_hierarchical_category_with_english_name(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('taxonomy-test')->plainTextToken;
        $section = Category::query()->where('category_type', Category::TYPE_SECTION)->firstOrFail();

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/categories', [
                'name' => 'تصنيف جديد',
                'name_en' => 'New Category',
                'parent_id' => $section->id,
                'description' => 'وصف',
                'description_en' => 'Description',
                'icon' => 'shield',
            ])
            ->assertCreated()
            ->assertJsonPath('data.category_type', Category::TYPE_CATEGORY)
            ->assertJsonPath('data.level', 2);

        $this->assertDatabaseHas('categories', ['name' => 'تصنيف جديد', 'name_en' => 'New Category', 'parent_id' => $section->id]);
    }

    public function test_admin_cannot_create_circular_hierarchy(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('taxonomy-test')->plainTextToken;

        $child = Category::query()->where('category_type', Category::TYPE_CATEGORY)->firstOrFail();

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/categories/' . $child->id, [
                'name' => $child->name,
                'parent_id' => $child->id,
            ])
            ->assertStatus(422);

        // A descendant must also never be chosen as a parent.
        $detail = Category::query()->where('category_type', Category::TYPE_DETAIL)->firstOrFail();
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/categories/' . $child->id, [
                'name' => $child->name,
                'parent_id' => $detail->id,
            ])
            ->assertStatus(422);
    }

    public function test_admin_cannot_create_duplicate_sibling_name(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('taxonomy-test')->plainTextToken;
        $category = Category::query()->where('category_type', Category::TYPE_CATEGORY)->firstOrFail();

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/admin/categories', [
                'name' => $category->name,
                'parent_id' => $category->parent_id,
            ])
            ->assertStatus(422);
    }

    public function test_admin_category_stats_are_returned(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('taxonomy-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/categories/stats')
            ->assertOk()
            ->assertJsonStructure(['success', 'stats' => ['total', 'sections', 'categories', 'details']]);
    }

    public function test_matching_weight_settings_must_sum_to_one_hundred(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('taxonomy-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/settings', [
                'settings' => [
                    'matching_weight_eta' => 30,
                    'matching_weight_rating' => 30,
                    'matching_weight_completion' => 15,
                    'matching_weight_acceptance' => 10,
                    'matching_weight_workload' => 10,
                    'matching_weight_gps' => 5,
                ],
            ])
            ->assertStatus(422);

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/admin/settings', [
                'settings' => [
                    'matching_weight_eta' => 35,
                    'matching_weight_rating' => 25,
                    'matching_weight_completion' => 15,
                    'matching_weight_acceptance' => 10,
                    'matching_weight_workload' => 10,
                    'matching_weight_gps' => 5,
                ],
            ])
            ->assertOk();
    }
}
