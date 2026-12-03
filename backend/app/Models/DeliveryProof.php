<?php

declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliveryProof extends Model
{
    use HasFactory;
    protected $fillable = ['delivery_id','verified_by_user_id','method','reference','verified_at','recipient_name','notes','signature_data','latitude','longitude','proof_image_path'];
    protected function casts(): array { return ['verified_at' => 'datetime', 'signature_data' => 'encrypted', 'latitude' => 'decimal:7', 'longitude' => 'decimal:7']; }
    public function delivery(): BelongsTo { return $this->belongsTo(Delivery::class); }
    public function verifier(): BelongsTo { return $this->belongsTo(User::class, 'verified_by_user_id'); }
}
