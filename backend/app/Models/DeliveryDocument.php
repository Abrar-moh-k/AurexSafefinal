<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryDocument extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','document_type','document_number','file_path','disk','issued_at','expires_at','review_status','reviewed_by','reviewed_at','rejection_reason'];
    protected function casts(): array { return ['issued_at'=>'date','expires_at'=>'date','reviewed_at'=>'datetime']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
}
