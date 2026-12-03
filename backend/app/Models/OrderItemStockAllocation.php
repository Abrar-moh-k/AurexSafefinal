<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class OrderItemStockAllocation extends Model
{
    protected $fillable = ['order_item_id', 'inventory_stock_id', 'location_id', 'quantity', 'restored_at'];

    protected function casts(): array
    {
        return ['quantity' => 'integer', 'restored_at' => 'datetime'];
    }

    public function stock(): BelongsTo
    {
        return $this->belongsTo(InventoryStock::class, 'inventory_stock_id');
    }

    public function location(): BelongsTo
    {
        return $this->belongsTo(InventoryLocation::class, 'location_id');
    }
}
