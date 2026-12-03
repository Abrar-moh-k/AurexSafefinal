<?php

declare(strict_types=1);

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class ContactVerificationCodeNotification extends Notification
{
    use Queueable;

    public function __construct(
        private readonly string $code,
        private readonly string $channel,
        private readonly int $expiresInMinutes = 15,
    ) {
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $label = $this->channel === 'email' ? 'البريد الإلكتروني' : 'رقم الهاتف';

        return (new MailMessage)
            ->subject('AurexSafe — رمز التحقق')
            ->greeting('مرحبًا،')
            ->line("لتأكيد تغيير {$label} في حسابك على AurexSafe، استخدم رمز التحقق التالي:")
            ->line("**{$this->code}**")
            ->line("الرمز صالح لمدة {$this->expiresInMinutes} دقيقة ولمرة واحدة فقط.")
            ->line('إذا لم تطلب هذا التغيير، تجاهل هذه الرسالة ولن يتغير أي شيء في حسابك.');
    }
}
