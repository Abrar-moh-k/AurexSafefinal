<?php

declare(strict_types=1);

namespace App\Models;

use App\Notifications\CustomerResetPasswordNotification;
use Illuminate\Auth\Passwords\CanResetPassword;
use Illuminate\Contracts\Auth\CanResetPassword as CanResetPasswordContract;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable implements CanResetPasswordContract
{
    use CanResetPassword, HasApiTokens, HasFactory, Notifiable;

    protected $fillable = [
        'name',
        'email',
        'password',
        'phone',
        'profile_image',
        'address_governorate',
        'address_city',
        'address_district',
        'address_street',
        'address_details',
        'role',
        'status',
        'reward_points',
        'status_reason',
        'status_changed_at',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'phone_verified_at' => 'datetime',
            'password' => 'hashed',
            'last_login_at' => 'datetime',
            'status_changed_at' => 'datetime',
            'reward_points' => 'integer',
        ];
    }

    public function sendPasswordResetNotification($token): void
    {
        $this->notify(new CustomerResetPasswordNotification($token));
    }

    public function deliveryAddress(): array
    {
        return array_filter([
            'governorate' => $this->address_governorate,
            'city' => $this->address_city,
            'district' => $this->address_district,
            'street' => $this->address_street,
            'details' => $this->address_details,
        ], static fn (?string $value): bool => $value !== null && $value !== '');
    }

    public function cart(): HasOne
    {
        return $this->hasOne(Cart::class, 'customer_id');
    }

    public function vendor(): HasOne
    {
        return $this->hasOne(Vendor::class, 'user_id');
    }

    public function deliveryDriver(): HasOne
    {
        return $this->hasOne(DeliveryDriver::class, 'user_id');
    }

    public function settings(): HasOne
    {
        return $this->hasOne(UserSettings::class, 'user_id');
    }

    public function adminRoles(): BelongsToMany
    {
        return $this->belongsToMany(Role::class, 'role_user');
    }

    public function activityLogs(): HasMany
    {
        return $this->hasMany(ActivityLog::class);
    }

    public function hasAdminPermission(string $permission): bool
    {
        if (!$this->isAdmin()) return false;
        if ($this->adminRoles()->where('slug', 'super-admin')->exists()) return true;
        return $this->adminRoles()->whereHas('permissions', static fn ($query) => $query->where('slug', $permission))->exists();
    }

    public function adminRoleNames(): array
    {
        return $this->adminRoles()->pluck('name')->values()->all();
    }

    public function isCustomer(): bool
    {
        return $this->role === 'customer';
    }

    public function isVendor(): bool
    {
        return $this->role === 'vendor';
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isActive(): bool
    {
        return $this->status === 'active';
    }
}
