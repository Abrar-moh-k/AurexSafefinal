<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Category;
use App\Models\Vendor;
use Symfony\Component\HttpFoundation\Response;

/**
 * Validates and normalises the multi-category set a vendor attaches to a
 * product or service.
 *
 * Rules enforced (see the marketplace brief):
 *   - the primary category is required and must be publishable by the vendor;
 *   - every additional category must be active and publishable;
 *   - the vendor cannot attach categories outside its approved scope;
 *   - duplicates are removed; only category ids are returned.
 */
class VendorCategoryService
{
    public function __construct(private readonly VendorEligibilityService $eligibility) {}

    /**
     * @return array{0: array<int, int>, 1: int} [categoryIds, primaryCategoryId]
     */
    public function resolve(Vendor $vendor, array $data, string $scopeType, int $fallbackPrimary): array
    {
        $rawIds = $data['category_ids'] ?? [];
        if (is_string($rawIds)) {
            $rawIds = array_filter(array_map('intval', explode(',', $rawIds)));
        }
        $primary = isset($data['primary_category_id'])
            ? (int) $data['primary_category_id']
            : (int) $data['category_id'];

        $ids = array_values(array_unique(array_map('intval', array_merge([$primary], (array) $rawIds))));

        $categories = Category::query()->whereIn('id', $ids)->where('status', 'active')->get();
        if ($categories->count() !== count($ids)) {
            abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'يحتوي اختيار التصنيف على تصنيف غير معتمد أو غير نشط.');
        }

        foreach ($categories as $category) {
            [$allowed, $reason] = $this->eligibility->canPublishInCategory($vendor, $category, $scopeType);
            abort_unless($allowed, Response::HTTP_FORBIDDEN, (string) $reason);
        }

        if (!in_array($primary, $ids, true)) {
            $primary = $ids[0];
        }

        return [$ids, $primary];
    }
}
