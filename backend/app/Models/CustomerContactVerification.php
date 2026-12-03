<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class CustomerContactVerification extends Model {
    use HasFactory;
    protected $fillable = ['user_id','channel','new_value','code_hash','expires_at','attempts','verified_at'];
    protected function casts(): array { return ['expires_at'=>'datetime','verified_at'=>'datetime']; }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
}
