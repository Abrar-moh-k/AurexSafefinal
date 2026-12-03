<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CommissionRule extends Model
{
    use HasFactory;
    protected $fillable = ['name', 'scope_type', 'category_id', 'vendor_id', 'product_rate', 'service_rate', 'status', 'effective_from', 'effective_to', 'created_by'];
    protected function casts(): array { return ['product_rate' => 'decimal:2', 'service_rate' => 'decimal:2', 'effective_from' => 'date', 'effective_to' => 'date']; }
    public function category(): BelongsTo { return $this->belongsTo(Category::class); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function creator(): BelongsTo { return $this->belongsTo(User::class, 'created_by'); }
    public function entries(): HasMany { return $this->hasMany(CommissionEntry::class); }
}
