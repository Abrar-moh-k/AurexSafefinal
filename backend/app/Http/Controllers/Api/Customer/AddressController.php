<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\CustomerAddressResource;
use App\Models\CustomerAddress;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AddressController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $addresses = CustomerAddress::query()->where('customer_id', $request->user()->id)->orderByDesc('is_default')->latest()->get();
        return response()->json(['success' => true, 'data' => CustomerAddressResource::collection($addresses)]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate($this->rules());
        $data['customer_id'] = $request->user()->id;
        $address = DB::transaction(function () use ($data, $request): CustomerAddress {
            $isFirst = ! CustomerAddress::query()->where('customer_id', $request->user()->id)->exists();
            $data['is_default'] = $isFirst || (bool) ($data['is_default'] ?? false);
            if ($data['is_default']) {
                CustomerAddress::query()->where('customer_id', $request->user()->id)->update(['is_default' => false]);
            }
            return CustomerAddress::query()->create($data);
        });
        return response()->json(['success' => true, 'data' => new CustomerAddressResource($address), 'message' => 'تمت إضافة العنوان بنجاح'], 201);
    }

    public function update(Request $request, CustomerAddress $address): JsonResponse
    {
        $this->authorizeAddress($request, $address);
        $data = $request->validate($this->rules(true));
        DB::transaction(function () use ($address, $data): void {
            if (($data['is_default'] ?? false) === true) {
                CustomerAddress::query()->where('customer_id', $address->customer_id)->whereKeyNot($address->id)->update(['is_default' => false]);
            }
            $address->update($data);
        });
        return response()->json(['success' => true, 'data' => new CustomerAddressResource($address->fresh()), 'message' => 'تم تحديث العنوان بنجاح']);
    }

    public function destroy(Request $request, CustomerAddress $address): JsonResponse
    {
        $this->authorizeAddress($request, $address);
        $replacement = null;
        DB::transaction(function () use ($address, &$replacement): void {
            $wasDefault = (bool) $address->is_default;
            $address->delete();
            if ($wasDefault) {
                $replacement = CustomerAddress::query()->where('customer_id', $address->customer_id)->latest()->first();
                $replacement?->update(['is_default' => true]);
            }
        });
        return response()->json(['success' => true, 'data' => null, 'message' => 'تم حذف العنوان بنجاح']);
    }

    public function setDefault(Request $request, CustomerAddress $address): JsonResponse
    {
        $this->authorizeAddress($request, $address);
        DB::transaction(function () use ($address): void {
            CustomerAddress::query()->where('customer_id', $address->customer_id)->update(['is_default' => false]);
            $address->refresh();
            $address->forceFill(['is_default' => true])->save();
        });
        return response()->json(['success' => true, 'data' => new CustomerAddressResource($address->fresh()), 'message' => 'تم اختيار العنوان الافتراضي']);
    }

    private function authorizeAddress(Request $request, CustomerAddress $address): void
    {
        abort_unless((int) $address->customer_id === (int) $request->user()->id, 404);
    }

    private function rules(bool $partial = false): array
    {
        $required = $partial ? 'sometimes' : 'required';
        return [
            'label' => [$required, 'string', 'max:80'],
            'governorate' => [$required, 'string', 'max:100'],
            'city' => [$required, 'string', 'max:100'],
            'district' => ['nullable', 'string', 'max:120'],
            'street' => [$required, 'string', 'max:180'],
            'details' => ['nullable', 'string', 'max:1000'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'is_default' => ['sometimes', 'boolean'],
        ];
    }
}
