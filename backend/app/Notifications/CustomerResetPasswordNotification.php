<?php

declare(strict_types=1);

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class CustomerResetPasswordNotification extends Notification
{
    use Queueable;

    public function __construct(private readonly string $token)
    {
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $baseUrl = rtrim((string) env('AUREXSAFE_RESET_URL', 'aurexsafe://reset-password'), '/');
        $resetUrl = $baseUrl . '?token=' . urlencode($this->token)
            . '&email=' . urlencode((string) $notifiable->email);

        return (new MailMessage)
            ->subject('AurexSafe Password Reset')
            ->greeting('Hello ' . $notifiable->name . ',')
            ->line('We received a request to reset your AurexSafe password.')
            ->action('Reset My Password', $resetUrl)
            ->line('This link will expire according to your Laravel password broker settings.')
            ->line('If you did not request this, you can safely ignore this email.');
    }
}
