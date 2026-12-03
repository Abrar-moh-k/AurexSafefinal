<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ServiceVisitReport extends Model
{
    use HasFactory;

    protected $fillable = [
        'service_request_id',
        'vendor_id',
        'report_number',
        'technician_name',
        'technician_phone',
        'visit_status',
        'findings',
        'actions_taken',
        'recommendations',
        'safety_compliance_result',
        'next_inspection_due_at',
        'before_images',
        'after_images',
        'report_pdf_url',
        'customer_acknowledged_at',
    ];

    protected function casts(): array
    {
        return [
            'next_inspection_due_at' => 'date',
            'before_images' => 'array',
            'after_images' => 'array',
            'customer_acknowledged_at' => 'datetime',
        ];
    }

    public function serviceRequest(): BelongsTo
    {
        return $this->belongsTo(ServiceRequest::class);
    }

    public function vendor(): BelongsTo
    {
        return $this->belongsTo(Vendor::class);
    }
}
