<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Jobs\SweepExpiredDeliveryOffers;
use Illuminate\Console\Command;

class ExpireDeliveryOffersCommand extends Command
{
    protected $signature = 'delivery:expire-offers';

    protected $description = 'Expire stale delivery matching offers and advance matching to the next candidate';

    public function handle(): int
    {
        SweepExpiredDeliveryOffers::dispatch();

        $this->info('تم نشر مهمة انتهاء صلاحية عروض التوصيل.');

        return self::SUCCESS;
    }
}
