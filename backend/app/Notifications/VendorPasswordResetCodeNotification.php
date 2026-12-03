<?php

declare(strict_types=1);

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class VendorPasswordResetCodeNotification extends Notification
{
    use Queueable;

    public function __construct(public readonly string $code) {}

    public function via(object $notifiable): array { return ['mail']; }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage())
            ->subject('رمز استعادة كلمة مرور AurexSafe Vendor')
            ->greeting('مرحبًا بك في AurexSafe Vendor')
            ->line('استخدم رمز التحقق التالي لإعادة تعيين كلمة المرور:')
            ->line($this->code)
            ->line('صلاحية الرمز عشر دقائق ويستخدم مرة واحدة فقط.')
            ->line('إذا لم تطلب هذه العملية، تجاهل الرسالة ولا تشارك الرمز مع أي شخص.');
    }
}
