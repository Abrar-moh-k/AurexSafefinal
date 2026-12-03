<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryLocationLog;
use Illuminate\Support\Carbon;

class DeliveryLocationService
{
    public function record(DeliveryDriver $driver, ?Delivery $delivery, array $data): DeliveryLocationLog
    {
        $clientEventId = isset($data['client_event_id']) && is_string($data['client_event_id']) && trim($data['client_event_id']) !== ''
            ? trim($data['client_event_id'])
            : null;

        $attributes = [
            'delivery_driver_id' => $driver->id,
            'delivery_id' => $delivery?->id,
            'latitude' => $data['latitude'],
            'longitude' => $data['longitude'],
            'accuracy' => $data['accuracy'] ?? null,
            'speed' => $data['speed'] ?? null,
            'heading' => $data['heading'] ?? null,
            'client_event_id' => $clientEventId,
            'recorded_at' => isset($data['recorded_at']) ? Carbon::parse($data['recorded_at'])->utc() : now()->utc(),
        ];

        if ($clientEventId === null) {
            return DeliveryLocationLog::create($attributes);
        }

        // The database unique index plus firstOrCreate's unique-violation retry
        // handles simultaneous retries without overwriting the original event.
        return DeliveryLocationLog::firstOrCreate(
            ['delivery_driver_id' => $driver->id, 'client_event_id' => $clientEventId],
            $attributes,
        );
    }

    /**
     * Batch sync for offline queued GPS coordinates, ordered chronologically and
     * deduplicated by `client_event_id`.
     */
    public function recordBatch(DeliveryDriver $driver, array $entries): array
    {
        usort($entries, static function (array $a, array $b): int {
            return strcmp((string) ($a['recorded_at'] ?? ''), (string) ($b['recorded_at'] ?? ''));
        });

        $synced = 0;
        $skipped = 0;
        $duplicates = 0;
        $conflicts = 0;
        $acknowledged = [];
        $rejected = [];

        foreach ($entries as $entry) {
            $eventId = isset($entry['client_event_id']) ? trim((string) $entry['client_event_id']) : '';
            $delivery = null;
            if (!empty($entry['delivery_id'])) {
                $delivery = Delivery::query()
                    ->whereKey($entry['delivery_id'])
                    ->where('delivery_driver_id', $driver->id)
                    ->first();
                if ($delivery === null) {
                    $skipped++;
                    if ($eventId !== '') $rejected[] = $eventId;
                    continue;
                }
            }
            $event = $this->record($driver, $delivery, $entry);
            if ($event->wasRecentlyCreated) {
                $synced++;
            } elseif ($this->sameEvent($event, $delivery, $entry)) {
                $duplicates++;
            } else {
                $conflicts++;
                if ($eventId !== '') $rejected[] = $eventId;
                continue;
            }
            if ($eventId !== '') $acknowledged[] = $eventId;
        }

        // A malformed batch must not acknowledge a key that also conflicted.
        $acknowledged = array_values(array_diff(array_unique($acknowledged), $rejected));
        return ['synced' => $synced, 'skipped' => $skipped, 'duplicates' => $duplicates, 'conflicts' => $conflicts,
            'acknowledged_event_ids' => $acknowledged, 'rejected_event_ids' => array_values(array_unique($rejected))];
    }

    private function sameEvent(DeliveryLocationLog $event, ?Delivery $delivery, array $entry): bool
    {
        if (($event->delivery_id === null ? null : (int) $event->delivery_id) !== ($delivery === null ? null : (int) $delivery->id)) return false;
        foreach (['latitude' => 7, 'longitude' => 7, 'accuracy' => 2, 'speed' => 2, 'heading' => 2] as $key => $precision) {
            $incoming = $entry[$key] ?? null;
            $stored = $event->{$key};
            if (($incoming === null) !== ($stored === null)) return false;
            if ($incoming !== null && round((float) $incoming, $precision) !== round((float) $stored, $precision)) return false;
        }
        if (!empty($entry['recorded_at']) && ($event->recorded_at === null
            || Carbon::parse($entry['recorded_at'])->utc()->format('Y-m-d H:i:s') !== $event->recorded_at->copy()->utc()->format('Y-m-d H:i:s'))) {
            return false;
        }
        return true;
    }
}
