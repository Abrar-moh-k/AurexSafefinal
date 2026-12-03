<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Dispute extends Model
{
    use HasFactory;
    protected $fillable = ['complaint_id', 'order_id', 'service_request_id', 'customer_id', 'vendor_id', 'case_number', 'priority', 'status', 'decision', 'resolution', 'refund_amount', 'vendor_liability_amount', 'evidence_url', 'evidence_name', 'decided_by', 'decided_at'];
    protected function casts(): array { return ['refund_amount' => 'decimal:2', 'vendor_liability_amount' => 'decimal:2', 'decided_at' => 'datetime']; }
    public function complaint(): BelongsTo { return $this->belongsTo(Complaint::class); }
    public function order(): BelongsTo { return $this->belongsTo(Order::class); }
    public function serviceRequest(): BelongsTo { return $this->belongsTo(ServiceRequest::class); }
    public function customer(): BelongsTo { return $this->belongsTo(User::class, 'customer_id'); }
    public function vendor(): BelongsTo { return $this->belongsTo(Vendor::class); }
    public function decider(): BelongsTo { return $this->belongsTo(User::class, 'decided_by'); }
}
