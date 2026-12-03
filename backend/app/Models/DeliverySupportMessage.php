<?php
declare(strict_types=1);
namespace App\Models;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
class DeliverySupportMessage extends Model {
    use HasFactory;
    protected $fillable = ['ticket_id','sender_id','sender_type','message','attachment_path'];
    public function ticket(): BelongsTo { return $this->belongsTo(DeliverySupportTicket::class, 'ticket_id'); }
}
