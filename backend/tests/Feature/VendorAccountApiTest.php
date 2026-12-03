<?php

declare(strict_types=1);
namespace Tests\Feature;
use App\Models\User;
use App\Models\VendorWallet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;
class VendorAccountApiTest extends TestCase
{
 use RefreshDatabase;
 private function authVendor():array{$u=User::factory()->create(['role'=>'vendor','status'=>'active','password'=>'OldPassword123!']);$v=$u->vendor()->create(['store_name'=>'Account Store','store_description'=>'متجر اختبار لإدارة الحساب والمالية.','business_type'=>'security','status'=>'active']);$t=$u->createToken('vendor-account')->plainTextToken;return[$u,$v,$t];}
 public function test_vendor_can_update_profile_and_change_password_securely():void{$this->seed();[$u,$v,$t]=$this->authVendor();$h=['Authorization'=>'Bearer '.$t];$this->withHeaders($h)->getJson('/api/vendor/profile')->assertOk()->assertJsonPath('data.vendor.store_name','Account Store');$this->withHeaders($h)->putJson('/api/vendor/profile',['name'=>'اسم جديد','phone'=>'777000222','store_name'=>'متجر محدث','store_description'=>'وصف محدث لا يقل عن عشرة أحرف.','business_type'=>'networking'])->assertOk();$this->withHeaders($h)->putJson('/api/vendor/change-password',['current_password'=>'OldPassword123!','password'=>'NewPassword123!','password_confirmation'=>'NewPassword123!'])->assertOk();$this->assertTrue(Hash::check('NewPassword123!',$u->refresh()->password));}
 public function test_vendor_wallet_and_withdrawal_are_dynamic_and_balance_is_not_moved():void{$this->seed();[$u,$v,$t]=$this->authVendor();VendorWallet::create(['vendor_id'=>$v->id,'balance'=>500,'pending_balance'=>20,'lifetime_earnings'=>700,'total_withdrawn'=>100,'currency'=>'SAR','status'=>'active']);$h=['Authorization'=>'Bearer '.$t];$this->withHeaders($h)->getJson('/api/vendor/wallet')->assertOk()->assertJsonPath('data.balance',500);$this->withHeaders($h)->postJson('/api/vendor/wallet/withdrawals',['amount'=>200,'reason'=>'طلب سحب اختبار','idempotency_key'=>'vendor-account-withdrawal-001'])->assertCreated()->assertJsonPath('data.status','requested');$this->assertDatabaseHas('vendor_wallets',['vendor_id'=>$v->id,'balance'=>500]);$this->withHeaders($h)->postJson('/api/vendor/wallet/withdrawals',['amount'=>999,'reason'=>'مبلغ غير متاح','idempotency_key'=>'vendor-account-withdrawal-002'])->assertUnprocessable();}
}
