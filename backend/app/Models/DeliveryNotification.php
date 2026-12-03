<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryNotification extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','type','title','body','reference_type','reference_id','read_at'];
    protected function casts(): array { return ['read_at' => 'datetime']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
}
