<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class VendorQuotation extends Model
{
    use HasFactory;

    protected $fillable = [
        'quotation_number',
        'quote_request_id',
        'vendor_id',
        'subtotal',
        'tax_amount',
        'shipping_fee',
        'discount_amount',
        'total_amount',
        'currency',
        'delivery_days',
        'validity_days',
        'valid_until',
        'warranty_terms',
        'payment_terms',
        'technical_notes',
        'attachment_url',
        'status',
        'converted_order_id',
        'submitted_at',
        'responded_at',
    ];

    protected function casts(): array
    {
        return [
            'subtotal' => 'decimal:2',
            'tax_amount' => 'decimal:2',
            'shipping_fee' => 'decimal:2',
            'discount_amount' => 'decimal:2',
            'total_amount' => 'decimal:2',
            'delivery_days' => 'integer',
            'validity_days' => 'integer',
            'valid_until' => 'date',
            'submitted_at' => 'datetime',
            'responded_at' => 'datetime',
        ];
    }

    public function quoteRequest(): BelongsTo
    {
        return $this->belongsTo(QuoteRequest::class);
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }

    public function convertedOrder(): BelongsTo
    {
        return $this->belongsTo(Order::class, 'converted_order_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(VendorQuotationItem::class);
    }
}
