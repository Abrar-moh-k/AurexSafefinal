<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliverySafetyIncident extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','delivery_id','incident_type','description','latitude','longitude','attachment_path','status'];
    protected function casts(): array { return ['latitude'=>'decimal:7','longitude'=>'decimal:7']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
    public function delivery(): BelongsTo { return $this->belongsTo(Delivery::class); }
}
