<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
class DeliverySupportTicket extends Model {
    use HasFactory;
    protected $fillable = ['delivery_driver_id','delivery_id','ticket_number','category','subject','description','priority','status','assigned_admin_id','resolved_at'];
    protected function casts(): array { return ['resolved_at'=>'datetime']; }
    public function driver(): BelongsTo { return $this->belongsTo(DeliveryDriver::class, 'delivery_driver_id'); }
    public function delivery(): BelongsTo { return $this->belongsTo(Delivery::class); }
    public function messages(): HasMany { return $this->hasMany(DeliverySupportMessage::class, 'ticket_id'); }
}
