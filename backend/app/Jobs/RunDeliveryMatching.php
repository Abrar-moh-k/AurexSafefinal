<?php

declare(strict_types=1);

namespace App\Jobs;

use App\Models\Delivery;
use App\Services\Delivery\DeliveryMatchingService;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

/**
 * Queue-driven entry point for the hybrid courier matching engine.
 *
 * Dispatched automatically when a delivery becomes eligible for assignment
 * (e.g. a vendor marks an order ready for pickup). Running matching off the
 * request keeps the HTTP response fast and lets the queue retry on transient
 * database failures. The engine itself is idempotent, so a re-run of the same
 * delivery never creates a second concurrent offer.
 */
class RunDeliveryMatching implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(public int $deliveryId) {}

    public function handle(DeliveryMatchingService $matching): void
    {
        $delivery = Delivery::query()->find($this->deliveryId);
        if ($delivery === null) {
            return;
        }

        $matching->runMatching($delivery);
    }
}
