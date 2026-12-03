<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

/** Copy only. Originals remain in public storage until an operator secures them. */
class CopyLegacyDeliveryDocuments extends Command
{
    protected $signature = 'delivery:copy-legacy-documents {--apply : Copy verified files and update their disk pointer}';
    protected $description = 'Dry-run or copy legacy delivery documents to the private disk without deleting original files.';

    public function handle(): int
    {
        $apply = (bool) $this->option('apply');
        $candidateCount = 0;
        $problemCount = 0;

        DeliveryDocument::query()
            ->where('disk', 'public')
            ->whereNotNull('file_path')
            ->orderBy('id')
            ->chunkById(100, function ($documents) use ($apply, &$candidateCount, &$problemCount): void {
                foreach ($documents as $document) {
                    try {
                        $result = DB::transaction(function () use ($document, $apply): string {
                            DeliveryDriver::query()->lockForUpdate()->findOrFail($document->delivery_driver_id);
                            $current = DeliveryDocument::query()->lockForUpdate()->findOrFail($document->id);
                            if ($current->disk !== 'public' || $current->file_path === null) {
                                return 'already_changed';
                            }
                            $path = (string) $current->file_path;
                            if (!str_starts_with($path, 'delivery/documents/' . $current->delivery_driver_id . '/')
                                || str_contains($path, '..') || str_contains($path, "\\")) {
                                throw new \RuntimeException('invalid path');
                            }
                            $public = Storage::disk('public');
                            $private = Storage::disk('local');
                            if (!$public->exists($path)) {
                                throw new \RuntimeException('source missing');
                            }
                            $sourceHash = $this->digest($public->readStream($path));
                            if ($private->exists($path)) {
                                if (!hash_equals($sourceHash, $this->digest($private->readStream($path)))) {
                                    throw new \RuntimeException('destination conflict');
                                }
                            } elseif ($apply) {
                                $input = $public->readStream($path);
                                if (!is_resource($input)) {
                                    throw new \RuntimeException('source unreadable');
                                }
                                try {
                                    if (!$private->put($path, $input)) {
                                        throw new \RuntimeException('copy failed');
                                    }
                                } finally {
                                    fclose($input);
                                }
                                if (!hash_equals($sourceHash, $this->digest($private->readStream($path)))) {
                                    throw new \RuntimeException('copy digest mismatch');
                                }
                            }
                            // Recheck the source so an externally changed file is
                            // not silently accepted while the copy is being made.
                            if (!hash_equals($sourceHash, $this->digest($public->readStream($path)))) {
                                throw new \RuntimeException('source changed');
                            }
                            if ($apply) {
                                $current->update(['disk' => 'local']);
                            }
                            return 'candidate';
                        });
                        if ($result === 'candidate') {
                            $candidateCount++;
                        }
                    } catch (\Throwable $exception) {
                        $problemCount++;
                        // Only report the record ID and failure class, never
                        // document content or identity data.
                        $this->error('Document #' . $document->id . ': ' . $exception->getMessage());
                    }
                }
            });

        $this->info(($apply ? 'Copied/verified: ' : 'Dry-run candidates: ') . $candidateCount . '; problems: ' . $problemCount . '.');
        $this->warn('Original files remain on the public disk. Deny web access before rollout; copying alone does not protect those originals.');
        return $problemCount === 0 ? self::SUCCESS : self::FAILURE;
    }

    private function digest(mixed $stream): string
    {
        if (!is_resource($stream)) {
            throw new \RuntimeException('file unreadable');
        }
        try {
            $hash = hash_init('sha256');
            hash_update_stream($hash, $stream);
            return hash_final($hash);
        } finally {
            fclose($stream);
        }
    }
}
