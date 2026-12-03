<?php

declare(strict_types=1);
namespace Tests\Feature;
use App\Models\Category;
use App\Models\Product;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;
class VendorCatalogApiTest extends TestCase
{
    use RefreshDatabase;
    private function vendor(string $email, string $store): array
    {
        $user=User::factory()->create(['email'=>$email,'role'=>'vendor','status'=>'active']); $vendor=$user->vendor()->create(['store_name'=>$store,'status'=>'active']); return [$user,$vendor];
    }
    public function test_vendor_can_manage_own_products_and_new_product_is_pending(): void
    {
        $this->seed(); [$user,$vendor]=$this->vendor('catalog-vendor@example.com','Catalog Store'); $category=Category::query()->firstOrFail(); $token=$user->createToken('vendor-catalog')->plainTextToken; $headers=['Authorization'=>'Bearer '.$token];
        $created=$this->withHeaders($headers)->postJson('/api/vendor/products',['name'=>'كاميرا Vendor','description'=>'كاميرا مراقبة عالية الدقة للاختبار.','category_id'=>$category->id,'price'=>99.5,'stock_quantity'=>12,'currency'=>'SAR'])->assertCreated()->assertJsonPath('data.status','pending');
        $id=$created->json('data.id'); $this->withHeaders($headers)->getJson('/api/vendor/products')->assertOk()->assertJsonPath('data.0.id',$id)->assertJsonPath('stats.pending',1); $this->withHeaders($headers)->putJson('/api/vendor/products/'.$id,['name'=>'كاميرا محدثة','description'=>'وصف محدث للمنتج مع تفاصيل كافية.','category_id'=>$category->id,'price'=>110,'stock_quantity'=>8,'currency'=>'SAR'])->assertOk()->assertJsonPath('data.status','pending');
        $this->assertDatabaseHas('products',['id'=>$id,'vendor_id'=>$vendor->id,'status'=>'pending']);
    }
    public function test_vendor_cannot_access_another_vendors_product(): void
    {
        $this->seed(); [$owner,$vendor]=$this->vendor('owner-product@example.com','Owner Store'); [$other]=$this->vendor('other-product@example.com','Other Store'); $category=Category::query()->firstOrFail(); $product=Product::create(['vendor_id'=>$vendor->id,'category_id'=>$category->id,'name'=>'Private Product','description'=>'منتج خاص لا يجب كشفه.','price'=>20,'currency'=>'SAR','stock_quantity'=>1,'status'=>'pending']); $token=$other->createToken('vendor-other')->plainTextToken; $this->withHeader('Authorization','Bearer '.$token)->getJson('/api/vendor/products/'.$product->id)->assertNotFound();
    }
    public function test_vendor_can_manage_services_and_service_is_pending(): void
    {
        $this->seed(); [$user,$vendor]=$this->vendor('service-vendor@example.com','Service Store'); $category=Category::query()->firstOrFail(); $token=$user->createToken('vendor-services')->plainTextToken; $headers=['Authorization'=>'Bearer '.$token]; $created=$this->withHeaders($headers)->postJson('/api/vendor/services',['name'=>'تركيب شبكة آمنة','description'=>'خدمة تركيب وتهيئة شبكة آمنة للمنشآت.','category_id'=>$category->id,'price'=>300,'price_unit'=>'per service','duration_minutes'=>180,'coverage_areas'=>['صنعاء'],'available_time_slots'=>['10:00'],'availability_status'=>'available'])->assertCreated()->assertJsonPath('data.status','pending'); $id=$created->json('data.id'); $this->withHeaders($headers)->getJson('/api/vendor/services')->assertOk()->assertJsonPath('data.0.id',$id)->assertJsonPath('stats.pending',1); $this->assertDatabaseHas('services',['id'=>$id,'vendor_id'=>$vendor->id,'status'=>'pending']);
    }
}
