<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CommissionEntry extends Model
{
    use HasFactory;
    protected $fillable = ['order_id', 'service_request_id', 'vendor_id', 'commission_rule_id', 'gross_amount', 'commission_rate', 'platform_amount', 'vendor_amount', 'status', 'calculated_at', 'paid_at', 'metadata'];
    protected function casts(): array { return ['gross_amount' => 'decimal:2', 'commission_rate' => 'decimal:2', 'platform_amount' => 'decimal:2', 'vendor_amount' => 'decimal:2', 'calculated_at' => 'datetime', 'paid_at' => 'datetime', 'metadata' => 'array']; }
    public function order(): BelongsTo { return $this->belongsTo(Order::class); }
    public function serviceRequest(): BelongsTo { return $this->belongsTo(ServiceRequest::class); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function rule(): BelongsTo { return $this->belongsTo(CommissionRule::class, 'commission_rule_id'); }
}
