<?php

declare(strict_types=1);

namespace App\Jobs;

use App\Services\Delivery\DeliveryMatchingService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

/**
 * Server-side expiry sweep for delivery matching offers.
 *
 * Runs on the queue so offer timeouts never depend on the driver app being
 * online. The matching engine advances to the next candidate for each expired
 * offer.
 */
class SweepExpiredDeliveryOffers implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function handle(DeliveryMatchingService $matching): void
    {
        $matching->expireOffers();
    }
}
