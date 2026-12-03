<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ProductReturn extends Model
{
    use HasFactory;

    protected $fillable = [
        'return_number',
        'order_id',
        'customer_id',
        'vendor_id',
        'return_type',
        'reason',
        'customer_notes',
        'evidence_images',
        'status',
        'vendor_response_notes',
        'inspection_notes',
        'restock_approved',
        'requested_refund_amount',
        'approved_refund_amount',
        'refund_request_id',
        'dispute_id',
        'reviewed_by',
        'reviewed_at',
        'received_at',
        'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'evidence_images' => 'array',
            'restock_approved' => 'boolean',
            'requested_refund_amount' => 'decimal:2',
            'approved_refund_amount' => 'decimal:2',
            'reviewed_at' => 'datetime',
            'received_at' => 'datetime',
            'completed_at' => 'datetime',
        ];
    }

    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'customer_id');
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function refundRequest(): BelongsTo
    {
        return $this->belongsTo(RefundRequest::class);
    }

    public function dispute(): BelongsTo
    {
        return $this->belongsTo(Dispute::class);
    }

    public function items(): HasMany
    {
        return $this->hasMany(ProductReturnItem::class);
    }
}
