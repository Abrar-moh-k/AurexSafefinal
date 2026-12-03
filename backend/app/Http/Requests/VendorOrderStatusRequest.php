<?php

declare(strict_types=1);
namespace App\Http\Requests;
use Illuminate\Foundation\Http\FormRequest;
class VendorOrderStatusRequest extends FormRequest
{
 public function authorize(): bool{return $this->user()?->role==='vendor';}
 public function rules(): array{return ['status'=>['required','in:accepted,processing,ready_for_pickup,shipped,delivered,cancelled'],'reason'=>['nullable','string','min:3','max:1000']];}
}
