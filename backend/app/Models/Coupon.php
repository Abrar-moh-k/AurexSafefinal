<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Coupon extends Model
{
    use HasFactory;
    protected $fillable = ['code', 'discount_type', 'discount_value', 'minimum_order_amount', 'usage_limit', 'used_count', 'starts_at', 'ends_at', 'status', 'product_ids', 'category_ids', 'created_by'];
    protected function casts(): array { return ['discount_value' => 'decimal:2', 'minimum_order_amount' => 'decimal:2', 'starts_at' => 'datetime', 'ends_at' => 'datetime', 'product_ids' => 'array', 'category_ids' => 'array']; }
    public function creator(): BelongsTo { return $this->belongsTo(User::class, 'created_by'); }
}
