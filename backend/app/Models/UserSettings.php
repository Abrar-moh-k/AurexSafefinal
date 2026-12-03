<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UserSettings extends Model
{
    use HasFactory;

    protected $table = 'user_settings';

    protected $fillable = [
        'user_id',
        'language',
        'theme',
        'font_size',
        'notification_orders',
        'notification_services',
        'notification_offers',
        'notification_chat',
        'notification_marketing',
        'notifications_enabled',
    ];

    protected function casts(): array
    {
        return [
            'notification_orders' => 'boolean',
            'notification_services' => 'boolean',
            'notification_offers' => 'boolean',
            'notification_chat' => 'boolean',
            'notification_marketing' => 'boolean',
            'notifications_enabled' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
