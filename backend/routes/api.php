<?php

declare(strict_types=1);

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\PaymentWebhookController;
use App\Http\Controllers\Api\Customer\CategoriesController;
use App\Http\Controllers\Api\Customer\HomeController;
use App\Http\Controllers\Api\Customer\CartController;
use App\Http\Controllers\Api\Customer\MetaController;
use App\Http\Controllers\Api\Customer\OrderController;
use App\Http\Controllers\Api\Customer\ProductController;
use App\Http\Controllers\Api\Customer\SearchController;
use App\Http\Controllers\Api\Customer\ServiceController;
use App\Http\Controllers\Api\Customer\VendorStoreController;
use App\Http\Controllers\Api\Customer\ServiceRequestController as CustomerServiceRequestController;
use App\Http\Controllers\Api\Customer\ChatController;
use App\Http\Controllers\Api\Customer\ChatbotController;
use App\Http\Controllers\Api\Customer\ComplaintController;
use App\Http\Controllers\Api\Customer\NotificationController;
use App\Http\Controllers\Api\Customer\UploadController;
use App\Http\Controllers\Api\Customer\AccountController;
use App\Http\Controllers\Api\Customer\ContactVerificationController;
use App\Http\Controllers\Api\Customer\FavoriteController;
use App\Http\Controllers\Api\Customer\AddressController;
use App\Http\Controllers\Api\Customer\ReviewController;
use App\Http\Controllers\Api\Customer\PaymentController;
use App\Http\Controllers\Api\Customer\DeviceController;
use App\Http\Controllers\Api\Delivery\DeliveryAuthController;
use App\Http\Controllers\Api\Delivery\DeliveryController;
use App\Http\Controllers\Api\Delivery\DeliveryOfferController;
use App\Http\Controllers\Api\Admin\AdminAuthController;
use App\Http\Controllers\Api\Admin\AdminDeliveryController;
use App\Http\Controllers\Api\Admin\AdminDashboardController;
use App\Http\Controllers\Api\Admin\AdminUserController;
use App\Http\Controllers\Api\Admin\AdminVendorController;
use App\Http\Controllers\Api\Admin\AdminCategoryController;
use App\Http\Controllers\Api\Admin\AdminProductController;
use App\Http\Controllers\Api\Admin\AdminServiceController;
use App\Http\Controllers\Api\Admin\AdminOrderController;
use App\Http\Controllers\Api\Admin\AdminServiceRequestController;
use App\Http\Controllers\Api\Admin\AdminComplaintController;
use App\Http\Controllers\Api\Admin\AdminChatController;
use App\Http\Controllers\Api\Admin\AdminChatbotController;
use App\Http\Controllers\Api\Admin\AdminNotificationController;
use App\Http\Controllers\Api\Admin\AdminReportsController;
use App\Http\Controllers\Api\Admin\AdminSettingsController;
use App\Http\Controllers\Api\Admin\AdminRoleController;
use App\Http\Controllers\Api\Admin\AdminPaymentController;
use App\Http\Controllers\Api\Admin\AdminCommissionController;
use App\Http\Controllers\Api\Admin\AdminWalletController;
use App\Http\Controllers\Api\Admin\AdminDisputeController;
use App\Http\Controllers\Api\Admin\AdminActivityLogController;
use App\Http\Controllers\Api\Admin\AdminMarketingController;
use App\Http\Controllers\Api\Admin\AdminFinanceWorkflowController;
use App\Http\Controllers\Api\Admin\AdminTeamController;
use App\Http\Controllers\Api\Admin\AdminSearchController;
use App\Http\Controllers\Api\Admin\AdminHealthController;
use App\Http\Controllers\Api\Admin\AdminWorkspaceController;
use App\Http\Controllers\Api\Vendor\ServiceRequestController as VendorServiceRequestController;
use App\Http\Controllers\Api\Vendor\AuthController as VendorAuthController;
use App\Http\Controllers\Api\Vendor\ProductController as VendorProductController;
use App\Http\Controllers\Api\Vendor\ServiceController as VendorServiceController;
use App\Http\Controllers\Api\Vendor\DashboardController as VendorDashboardController;
use App\Http\Controllers\Api\Vendor\OrderController as VendorOrderController;
use App\Http\Controllers\Api\Vendor\ChatbotController as VendorChatbotController;
use App\Http\Controllers\Api\Vendor\AccountController as VendorAccountController;
use App\Http\Controllers\Api\Vendor\ReportsController as VendorReportsController;
use App\Http\Controllers\Api\Vendor\ChatController as VendorChatController;
use App\Http\Controllers\Api\Vendor\NotificationController as VendorNotificationController;
use App\Http\Controllers\Api\Vendor\ComplaintController as VendorComplaintController;
use App\Http\Controllers\Api\Vendor\UploadController as VendorUploadController;
use App\Http\Controllers\Api\Vendor\VendorOnboardingController;
use App\Http\Controllers\Api\Vendor\InventoryController as VendorInventoryController;
use App\Http\Controllers\Api\Vendor\QuotationController as VendorQuotationController;
use App\Http\Controllers\Api\Vendor\ReturnController as VendorReturnController;
use App\Http\Controllers\Api\Delivery\DeliveryChatbotController;
use App\Http\Controllers\Api\Delivery\DeliveryDocumentController;
use App\Http\Controllers\Api\Delivery\DeliveryEarningsController;
use App\Http\Controllers\Api\Delivery\DeliveryNotificationController;
use App\Http\Controllers\Api\Delivery\DeliveryPayoutController;
use App\Http\Controllers\Api\Delivery\DeliveryPerformanceController;
use App\Http\Controllers\Api\Delivery\DeliveryProfileController;
use App\Http\Controllers\Api\Delivery\DeliveryRewardController;
use App\Http\Controllers\Api\Delivery\DeliverySafetyController;
use App\Http\Controllers\Api\Delivery\DeliveryShiftController;
use App\Http\Controllers\Api\Delivery\DeliverySupportController;
use App\Http\Controllers\Api\Admin\AdminDeliveryOpsController;
use App\Http\Controllers\Api\Admin\AdminDeliveryMatchingController;
use Illuminate\Support\Facades\Route;

Route::prefix('auth')->group(function (): void {
    Route::post('register', [AuthController::class, 'register'])
        ->middleware('throttle:auth');

    Route::post('login', [AuthController::class, 'login'])
        ->middleware('throttle:auth');

    Route::middleware('auth:sanctum')->group(function (): void {
        Route::get('check', [AuthController::class, 'check']);
        Route::get('me', [AuthController::class, 'me']);
        Route::post('logout', [AuthController::class, 'logout']);
    });
});

Route::get('products/{product}/reviews', [ReviewController::class, 'productReviews']);
Route::get('services/{service}/reviews', [ReviewController::class, 'serviceReviews']);

// Public read-only catalog browsing. Cart, checkout, orders, and service requests remain protected below.
Route::get('customer/home', [HomeController::class, 'publicIndex']);
Route::get('customer/categories', [CategoriesController::class, 'index']);
Route::get('customer/categories/{category}', [CategoriesController::class, 'show'])->whereNumber('category');
Route::get('customer/search', [SearchController::class, 'index']);
Route::get('customer/products/{product}', [ProductController::class, 'show']);
Route::get('customer/services/{service}', [ServiceController::class, 'show']);
Route::get('customer/vendors/{vendor}', [\App\Http\Controllers\Api\Customer\VendorStoreController::class, 'show']);

Route::post('webhooks/payments/{provider}', [PaymentWebhookController::class, 'handle'])->middleware('throttle:customer-api');

Route::prefix('delivery')->group(function (): void {
    Route::post('register', [DeliveryAuthController::class, 'register'])->middleware('throttle:auth');
    Route::post('login', [DeliveryAuthController::class, 'login'])->middleware('throttle:auth');
    Route::post('forgot-password', [DeliveryAuthController::class, 'forgotPassword'])->middleware('throttle:auth');
    Route::post('verify-reset-code', [DeliveryAuthController::class, 'verifyResetCode'])->middleware('throttle:auth');
    Route::post('reset-password', [DeliveryAuthController::class, 'resetPassword'])->middleware('throttle:auth');
    Route::middleware(['auth:sanctum', 'role:delivery', 'throttle:customer-api'])->group(function (): void {
        Route::get('me', [DeliveryAuthController::class, 'me']);
        Route::post('logout', [DeliveryAuthController::class, 'logout']);
        Route::get('dashboard', [DeliveryController::class, 'dashboard']);
        Route::put('availability', [DeliveryController::class, 'updateAvailability']);
        Route::get('deliveries', [DeliveryController::class, 'index']);
        Route::get('deliveries/{delivery}', [DeliveryController::class, 'show']);
        Route::put('deliveries/{delivery}/status', [DeliveryController::class, 'updateStatus']);
        Route::post('deliveries/{delivery}/status', [DeliveryController::class, 'updateStatus']);
        Route::put('deliveries/{delivery}/location', [DeliveryController::class, 'updateLocation']);
        Route::post('sync/locations', [DeliveryController::class, 'syncLocations']);
        Route::get('offers', [DeliveryOfferController::class, 'index']);
        Route::post('offers/{offer}/accept', [DeliveryOfferController::class, 'accept'])->whereNumber('offer');
        Route::post('offers/{offer}/reject', [DeliveryOfferController::class, 'reject'])->whereNumber('offer');
        Route::post('deliveries/{delivery}/confirm', [DeliveryController::class, 'confirmDelivery']);
        Route::get('deliveries/{delivery}/proof/image', [DeliveryController::class, 'proofImage']);
        Route::get('chatbot/history', [DeliveryChatbotController::class, 'history']);
        Route::post('chatbot', [DeliveryChatbotController::class, 'store'])->middleware('throttle:chatbot');

        // --- Verification / account state -----------------------------------
        Route::get('status', [DeliveryProfileController::class, 'status']);
        Route::put('profile', [DeliveryProfileController::class, 'update']);
        Route::put('profile/vehicle', [DeliveryProfileController::class, 'updateVehicle']);
        Route::post('profile/change-password', [DeliveryProfileController::class, 'changePassword']);
        Route::post('profile/closure-request', [DeliveryProfileController::class, 'requestClosure']);
        Route::post('devices', [DeliveryProfileController::class, 'registerDevice']);
        Route::post('device-token', [DeliveryProfileController::class, 'registerDevice']);
        Route::post('logout-all', [DeliveryProfileController::class, 'logoutAll']);

        // --- Notifications ---------------------------------------------------
        Route::get('notifications', [DeliveryNotificationController::class, 'index']);
        Route::get('notifications/unread-count', [DeliveryNotificationController::class, 'unreadCount']);
        Route::put('notifications/read-all', [DeliveryNotificationController::class, 'readAll']);
        Route::put('notifications/{notification}/read', [DeliveryNotificationController::class, 'read'])->whereNumber('notification');
        Route::delete('notifications/{notification}', [DeliveryNotificationController::class, 'destroy'])->whereNumber('notification');

        // --- Shifts -----------------------------------------------------------
        Route::get('shifts', [DeliveryShiftController::class, 'index']);
        Route::get('shifts/history', [DeliveryShiftController::class, 'history']);
        Route::post('shifts', [DeliveryShiftController::class, 'store']);
        Route::get('shifts/{shift}', [DeliveryShiftController::class, 'show'])->whereNumber('shift');
        Route::post('shifts/{shift}/book', [DeliveryShiftController::class, 'book'])->whereNumber('shift');
        Route::delete('shifts/{shift}/booking', [DeliveryShiftController::class, 'cancelBooking'])->whereNumber('shift');
        Route::post('shifts/{shift}/start', [DeliveryShiftController::class, 'start'])->whereNumber('shift');
        Route::post('shifts/{shift}/end', [DeliveryShiftController::class, 'end'])->whereNumber('shift');

        // --- Earnings / wallet / payouts --------------------------------------
        Route::get('earnings', [DeliveryEarningsController::class, 'index']);
        Route::get('earnings/summary', [DeliveryEarningsController::class, 'summary']);
        Route::get('earnings/transactions', [DeliveryEarningsController::class, 'transactions']);
        Route::get('earnings/report', [DeliveryEarningsController::class, 'report']);
        Route::get('wallet', [DeliveryEarningsController::class, 'wallet']);
        Route::get('payouts', [DeliveryPayoutController::class, 'index']);
        Route::post('payouts', [DeliveryPayoutController::class, 'store']);
        Route::get('payouts/{payout}', [DeliveryPayoutController::class, 'show'])->whereNumber('payout');

        // --- Performance / ratings / rewards -----------------------------------
        Route::get('performance', [DeliveryPerformanceController::class, 'index']);
        Route::get('ratings', [DeliveryPerformanceController::class, 'ratings']);
        Route::get('rewards', [DeliveryRewardController::class, 'index']);
        Route::get('rewards/history', [DeliveryRewardController::class, 'history']);

        // --- Documents ---------------------------------------------------------
        Route::get('documents', [DeliveryDocumentController::class, 'index']);
        Route::post('documents', [DeliveryDocumentController::class, 'store']);
        Route::get('documents/{document}/download', [DeliveryDocumentController::class, 'download'])->whereNumber('document');
        Route::put('documents/{document}', [DeliveryDocumentController::class, 'update'])->whereNumber('document');
        Route::delete('documents/{document}', [DeliveryDocumentController::class, 'destroy'])->whereNumber('document');

        // --- Support ------------------------------------------------------------
        Route::get('support/tickets', [DeliverySupportController::class, 'index']);
        Route::post('support/tickets', [DeliverySupportController::class, 'store']);
        Route::get('support/tickets/{ticket}', [DeliverySupportController::class, 'show'])->whereNumber('ticket');
        Route::post('support/tickets/{ticket}/messages', [DeliverySupportController::class, 'storeMessage'])->whereNumber('ticket');

        // --- Safety --------------------------------------------------------------
        Route::get('safety/incidents', [DeliverySafetyController::class, 'incidents']);
        Route::post('safety/incidents', [DeliverySafetyController::class, 'storeIncident']);
        Route::post('safety/location-share', [DeliverySafetyController::class, 'shareLocation']);
    });
});

Route::prefix('admin')->group(function (): void {
    Route::post('login', [AdminAuthController::class, 'login'])->middleware('throttle:admin-auth');
    Route::middleware(['auth:sanctum', 'role:admin'])->group(function (): void {
        Route::get('me', [AdminAuthController::class, 'me']);
        Route::post('logout', [AdminAuthController::class, 'logout']);
        Route::get('profile', [AdminAuthController::class, 'me']);
        Route::put('profile', [AdminAuthController::class, 'updateProfile']);
        Route::put('change-password', [AdminAuthController::class, 'changePassword']);
        Route::get('dashboard', [AdminDashboardController::class, 'index'])->middleware('admin.permission:view-dashboard');
        Route::get('workspace/badges', [AdminWorkspaceController::class, 'badges']);
        Route::get('workspace/navigation', [AdminWorkspaceController::class, 'navigation']);
        Route::get('search', [AdminSearchController::class, 'index']);
        Route::get('health', [AdminHealthController::class, 'index'])->middleware('admin.permission:view-platform-health');
        Route::get('me/sessions', [AdminTeamController::class, 'mySessions']);
        Route::delete('me/sessions/{token}', [AdminTeamController::class, 'revokeMySession'])->whereNumber('token');
        Route::get('deliveries', [AdminDeliveryController::class, 'index'])->middleware('admin.permission:manage-orders');
        Route::get('delivery-drivers', [AdminDeliveryController::class, 'drivers'])->middleware('admin.permission:manage-orders');
        Route::put('delivery-drivers/{driver}/status', [AdminDeliveryController::class, 'updateDriverStatus'])->middleware('admin.permission:manage-orders');
        Route::post('orders/{order}/delivery/assign', [AdminDeliveryController::class, 'assign'])->middleware('admin.permission:manage-orders');

        // --- Delivery operations (separate permissions per operation) ---------
        Route::get('delivery/matching', [AdminDeliveryMatchingController::class, 'index'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::get('delivery/matching/logs', [AdminDeliveryMatchingController::class, 'logs'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::get('delivery/matching/{delivery}', [AdminDeliveryMatchingController::class, 'show'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('delivery');
        Route::post('delivery/matching/{delivery}/run', [AdminDeliveryMatchingController::class, 'run'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('delivery');
        Route::post('delivery/matching/{delivery}/rerun', [AdminDeliveryMatchingController::class, 'rerun'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('delivery');
        Route::post('delivery/matching/{delivery}/assign', [AdminDeliveryMatchingController::class, 'assign'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('delivery');
        Route::get('delivery/shifts', [AdminDeliveryOpsController::class, 'shifts'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::post('delivery/shifts', [AdminDeliveryOpsController::class, 'storeShift'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::delete('delivery/shifts/{shift}', [AdminDeliveryOpsController::class, 'destroyShift'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('shift');
        Route::get('delivery/documents', [AdminDeliveryOpsController::class, 'documents'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::get('delivery/documents/{document}/download', [AdminDeliveryOpsController::class, 'downloadDocument'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('document');
        Route::put('delivery/documents/{document}/review', [AdminDeliveryOpsController::class, 'reviewDocument'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('document');
        Route::get('delivery/safety-incidents', [AdminDeliveryOpsController::class, 'safetyIncidents'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::put('delivery/safety-incidents/{incident}', [AdminDeliveryOpsController::class, 'updateIncident'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('incident');
        Route::get('delivery/support-tickets', [AdminDeliveryOpsController::class, 'supportTickets'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::post('delivery/support-tickets/{ticket}/reply', [AdminDeliveryOpsController::class, 'replyTicket'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('ticket');
        Route::put('delivery/support-tickets/{ticket}', [AdminDeliveryOpsController::class, 'updateTicket'])->middleware('admin.permission:manage-delivery-ops,manage-orders')->whereNumber('ticket');
        Route::get('delivery/payouts', [AdminDeliveryOpsController::class, 'payouts'])->middleware('admin.permission:manage-delivery-payouts,manage-payments');
        Route::put('delivery/payouts/{payout}', [AdminDeliveryOpsController::class, 'reviewPayout'])->middleware('admin.permission:manage-delivery-payouts,manage-payments')->whereNumber('payout');
        Route::get('delivery/rewards', [AdminDeliveryOpsController::class, 'rewards'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::post('delivery/rewards', [AdminDeliveryOpsController::class, 'storeReward'])->middleware('admin.permission:manage-delivery-ops,manage-orders');
        Route::get('users', [AdminUserController::class, 'index'])->middleware('admin.permission:manage-users');
        Route::get('users/{user}', [AdminUserController::class, 'show'])->middleware('admin.permission:manage-users');
        Route::put('users/{user}/status', [AdminUserController::class, 'updateStatus'])->middleware('admin.permission:manage-users');
        Route::get('vendors', [AdminVendorController::class, 'index'])->middleware('admin.permission:manage-vendors');
        Route::get('vendors/{vendor}', [AdminVendorController::class, 'show'])->middleware('admin.permission:manage-vendors');
        Route::post('vendors/{vendor}/under-review', [AdminVendorController::class, 'markUnderReview'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/request-info', [AdminVendorController::class, 'requestAdditionalInfo'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/documents/{document}/review', [AdminVendorController::class, 'reviewDocument'])->middleware('admin.permission:approve-vendors');
        Route::get('vendors/{vendor}/documents/{document}/download', [AdminVendorController::class, 'downloadDocument'])->middleware('admin.permission:manage-vendors');
        Route::post('vendors/{vendor}/bank-accounts/{bankAccount}/review', [AdminVendorController::class, 'reviewBankAccount'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/qualifications/{qualification}/review', [AdminVendorController::class, 'reviewQualification'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/approve', [AdminVendorController::class, 'approve'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/reject', [AdminVendorController::class, 'reject'])->middleware('admin.permission:approve-vendors');
        Route::post('vendors/{vendor}/suspend', [AdminVendorController::class, 'suspend'])->middleware('admin.permission:manage-vendors');
        Route::post('vendors/{vendor}/reactivate', [AdminVendorController::class, 'reactivate'])->middleware('admin.permission:manage-vendors');
        Route::get('categories/stats', [AdminCategoryController::class, 'stats'])->middleware('admin.permission:manage-categories');
        Route::apiResource('categories', AdminCategoryController::class)->middleware('admin.permission:manage-categories');
        Route::get('products', [AdminProductController::class, 'index'])->middleware('admin.permission:manage-products');
        Route::get('products/{product}', [AdminProductController::class, 'show'])->middleware('admin.permission:manage-products');
        Route::post('products/{product}/approve', [AdminProductController::class, 'approve'])->middleware('admin.permission:approve-products');
        Route::post('products/{product}/reject', [AdminProductController::class, 'reject'])->middleware('admin.permission:approve-products');
        Route::post('products/{product}/suspend', [AdminProductController::class, 'suspend'])->middleware('admin.permission:manage-products');
        Route::post('products/{product}/reactivate', [AdminProductController::class, 'reactivate'])->middleware('admin.permission:manage-products');
        Route::get('services', [AdminServiceController::class, 'index'])->middleware('admin.permission:manage-services');
        Route::get('services/{service}', [AdminServiceController::class, 'show'])->middleware('admin.permission:manage-services');
        Route::post('services/{service}/approve', [AdminServiceController::class, 'approve'])->middleware('admin.permission:approve-services');
        Route::post('services/{service}/reject', [AdminServiceController::class, 'reject'])->middleware('admin.permission:approve-services');
        Route::post('services/{service}/suspend', [AdminServiceController::class, 'suspend'])->middleware('admin.permission:manage-services');
        Route::post('services/{service}/reactivate', [AdminServiceController::class, 'reactivate'])->middleware('admin.permission:manage-services');
        Route::get('orders', [AdminOrderController::class, 'index'])->middleware('admin.permission:manage-orders');
        Route::get('orders/{order}', [AdminOrderController::class, 'show'])->middleware('admin.permission:manage-orders');
        Route::put('orders/{order}', [AdminOrderController::class, 'updateStatus'])->middleware('admin.permission:manage-orders');
        Route::put('orders/{order}/status', [AdminOrderController::class, 'updateStatus'])->middleware('admin.permission:manage-orders');
        Route::get('service-requests', [AdminServiceRequestController::class, 'index'])->middleware('admin.permission:manage-service-requests');
        Route::get('service-requests/{serviceRequest}', [AdminServiceRequestController::class, 'show'])->middleware('admin.permission:manage-service-requests');
        Route::put('service-requests/{serviceRequest}', [AdminServiceRequestController::class, 'updateStatus'])->middleware('admin.permission:manage-service-requests');
        Route::put('service-requests/{serviceRequest}/status', [AdminServiceRequestController::class, 'updateStatus'])->middleware('admin.permission:manage-service-requests');
        Route::get('complaints', [AdminComplaintController::class, 'index'])->middleware('admin.permission:manage-complaints');
        Route::get('complaints/{complaint}', [AdminComplaintController::class, 'show'])->middleware('admin.permission:manage-complaints');
        Route::put('complaints/{complaint}', [AdminComplaintController::class, 'updateStatus'])->middleware('admin.permission:manage-complaints');
        Route::put('complaints/{complaint}/status', [AdminComplaintController::class, 'updateStatus'])->middleware('admin.permission:manage-complaints');
        Route::get('chat', [AdminChatController::class, 'index'])->middleware('admin.permission:manage-complaints');
        Route::get('chat/{chatThread}', [AdminChatController::class, 'show'])->middleware('admin.permission:manage-complaints');
        Route::get('chatbot/history', [AdminChatbotController::class, 'history'])->middleware('admin.permission:use-admin-chatbot,view-dashboard');
        Route::post('chatbot', [AdminChatbotController::class, 'store'])->middleware(['admin.permission:use-admin-chatbot,view-dashboard', 'throttle:chatbot']);
        Route::get('notifications', [AdminNotificationController::class, 'index'])->middleware('admin.permission:manage-notifications');
        Route::post('notifications/{notification}/read', [AdminNotificationController::class, 'read'])->middleware('admin.permission:manage-notifications');
        Route::post('notifications/read-all', [AdminNotificationController::class, 'readAll'])->middleware('admin.permission:manage-notifications');
        Route::get('reports', [AdminReportsController::class, 'index'])->middleware('admin.permission:view-reports');
        Route::get('reports/export', [AdminReportsController::class, 'export'])->middleware('admin.permission:export-reports');
        Route::get('payments', [AdminPaymentController::class, 'index'])->middleware('admin.permission:view-payments');
        Route::get('payments/{payment}', [AdminPaymentController::class, 'show'])->middleware('admin.permission:view-payments');
        Route::post('payments/{payment}/verify', [AdminPaymentController::class, 'verify'])->middleware('admin.permission:manage-payments');
        Route::post('payments/{payment}/reject', [AdminPaymentController::class, 'reject'])->middleware('admin.permission:manage-payments');
        Route::post('payments/{payment}/refund-requests', [AdminFinanceWorkflowController::class, 'requestRefund'])->middleware('admin.permission:manage-refunds');
        Route::get('refund-requests', [AdminFinanceWorkflowController::class, 'refundQueue'])->middleware('admin.permission:approve-refunds,manage-refunds');
        Route::put('refund-requests/{refund}/review', [AdminFinanceWorkflowController::class, 'reviewRefund'])->middleware('admin.permission:approve-refunds');
        Route::post('refund-requests/{refund}/settle', [AdminFinanceWorkflowController::class, 'settleRefund'])->middleware('admin.permission:approve-refunds');
        Route::get('withdrawal-requests', [AdminFinanceWorkflowController::class, 'withdrawalQueue'])->middleware('admin.permission:approve-withdrawals,manage-withdrawals');
        Route::get('finance-workflow/policy', [AdminFinanceWorkflowController::class, 'policy'])->middleware('admin.permission:view-payments,approve-refunds,approve-withdrawals,manage-refunds,manage-withdrawals');
        Route::get('commission-rules', [AdminCommissionController::class, 'rules'])->middleware('admin.permission:manage-commissions');
        Route::post('commission-rules', [AdminCommissionController::class, 'storeRule'])->middleware('admin.permission:manage-commissions');
        Route::put('commission-rules/{commissionRule}', [AdminCommissionController::class, 'updateRule'])->middleware('admin.permission:manage-commissions');
        Route::get('commission-entries', [AdminCommissionController::class, 'entries'])->middleware('admin.permission:view-commissions');
        Route::get('wallets', [AdminWalletController::class, 'index'])->middleware('admin.permission:view-wallets');
        Route::get('wallets/{wallet}', [AdminWalletController::class, 'show'])->middleware('admin.permission:view-wallets');
        Route::post('wallets/{wallet}/withdrawal-requests', [AdminFinanceWorkflowController::class, 'requestWithdrawal'])->middleware('admin.permission:manage-withdrawals');
        Route::put('withdrawal-requests/{withdrawal}/review', [AdminFinanceWorkflowController::class, 'reviewWithdrawal'])->middleware('admin.permission:approve-withdrawals');
        Route::post('withdrawal-requests/{withdrawal}/settle', [AdminFinanceWorkflowController::class, 'settleWithdrawal'])->middleware('admin.permission:approve-withdrawals');
        Route::get('disputes', [AdminDisputeController::class, 'index'])->middleware('admin.permission:manage-disputes');
        Route::get('disputes/{dispute}', [AdminDisputeController::class, 'show'])->middleware('admin.permission:manage-disputes');
        Route::post('disputes/from-complaint/{complaint}', [AdminDisputeController::class, 'storeFromComplaint'])->middleware('admin.permission:manage-disputes');
        Route::put('disputes/{dispute}/status', [AdminDisputeController::class, 'updateStatus'])->middleware('admin.permission:manage-disputes');
        Route::get('activity-logs', [AdminActivityLogController::class, 'index'])->middleware('admin.permission:view-audit-logs');
        Route::get('coupons', [AdminMarketingController::class, 'coupons'])->middleware('admin.permission:manage-coupons');
        Route::post('coupons', [AdminMarketingController::class, 'storeCoupon'])->middleware('admin.permission:manage-coupons');
        Route::put('coupons/{coupon}', [AdminMarketingController::class, 'updateCoupon'])->middleware('admin.permission:manage-coupons');
        Route::get('banners', [AdminMarketingController::class, 'banners'])->middleware('admin.permission:manage-banners');
        Route::post('banners', [AdminMarketingController::class, 'storeBanner'])->middleware('admin.permission:manage-banners');
        Route::put('banners/{banner}', [AdminMarketingController::class, 'updateBanner'])->middleware('admin.permission:manage-banners');
        Route::get('settings', [AdminSettingsController::class, 'index'])->middleware('admin.permission:manage-settings');
        Route::put('settings', [AdminSettingsController::class, 'update'])->middleware('admin.permission:manage-settings');
        Route::get('roles', [AdminRoleController::class, 'index'])->middleware('admin.permission:manage-roles');
        Route::put('roles/{role}/permissions', [AdminRoleController::class, 'updatePermissions'])->middleware('admin.permission:manage-roles');
        Route::get('permissions/matrix', [AdminRoleController::class, 'matrix'])->middleware('admin.permission:manage-roles');
        Route::put('roles/{role}/permissions/{permission}', [AdminRoleController::class, 'togglePermission'])->middleware('admin.permission:manage-roles')->whereNumber('role')->whereNumber('permission');

        // --- Admin team & sessions -------------------------------------------
        Route::get('team', [AdminTeamController::class, 'index'])->middleware('admin.permission:manage-admin-users');
        Route::get('team/roles', [AdminTeamController::class, 'roles'])->middleware('admin.permission:manage-admin-users,manage-roles');
        Route::post('team', [AdminTeamController::class, 'store'])->middleware('admin.permission:manage-admin-users');
        Route::put('team/{user}', [AdminTeamController::class, 'update'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
        Route::put('team/{user}/roles', [AdminTeamController::class, 'updateRoles'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
        Route::put('team/{user}/status', [AdminTeamController::class, 'updateStatus'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
        Route::get('team/{user}/sessions', [AdminTeamController::class, 'sessions'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
        Route::post('team/{user}/sessions/revoke', [AdminTeamController::class, 'revokeSessions'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
        Route::post('team/{user}/reset-password', [AdminTeamController::class, 'resetPassword'])->middleware('admin.permission:manage-admin-users')->whereNumber('user');
    });
});

Route::prefix('customer')->group(function (): void {
    Route::post('register', [AuthController::class, 'customerRegister'])
        ->middleware('throttle:auth');

    Route::post('forgot-password', [AuthController::class, 'customerForgotPassword'])
        ->middleware('throttle:auth');

    Route::post('reset-password', [AuthController::class, 'customerResetPassword'])
        ->middleware('throttle:auth');

    Route::post('login', [AuthController::class, 'customerLogin'])
        ->middleware('throttle:auth');

    Route::middleware(['auth:sanctum', 'role:customer', 'throttle:customer-api'])->group(function (): void {
        Route::get('auth/check', [AuthController::class, 'check']);
        Route::get('profile', [AccountController::class, 'profile']);
        Route::get('account', [AccountController::class, 'profile']);
        Route::put('profile', [AccountController::class, 'updateProfile']);
        Route::post('profile/image', [AccountController::class, 'uploadProfileImage']);
        Route::get('settings', [AccountController::class, 'settings']);
        Route::put('settings', [AccountController::class, 'updateSettings']);
        Route::post('settings/change-password', [AccountController::class, 'changePassword']);
        Route::post('contact-verification', [ContactVerificationController::class, 'request'])
            ->middleware('throttle:auth');
        Route::post('contact-verification/confirm', [ContactVerificationController::class, 'confirm'])
            ->middleware('throttle:auth');
        Route::post('settings/logout-all', [AccountController::class, 'logoutAll']);
        Route::get('sessions', [AccountController::class, 'sessions']);
        Route::post('sessions/logout-others', [AccountController::class, 'logoutOtherSessions']);
        Route::delete('sessions/{session}', [AccountController::class, 'destroySession'])->whereNumber('session');
        Route::delete('account', [AccountController::class, 'deleteAccount']);
        Route::post('cart', [CartController::class, 'add']);
        Route::get('favorites', [FavoriteController::class, 'index']);
        Route::post('favorites/toggle', [FavoriteController::class, 'toggle']);
        Route::get('favorites/status', [FavoriteController::class, 'status']);
        Route::delete('favorites/{type}/{id}', [FavoriteController::class, 'destroy']);
        Route::get('cart', [CartController::class, 'index']);
        Route::put('cart/{item}', [CartController::class, 'update']);
        Route::delete('cart/{item}', [CartController::class, 'remove']);
        Route::post('cart/apply-coupon', [CartController::class, 'applyCoupon']);
        Route::post('orders', [OrderController::class, 'store']);
        Route::get('orders', [OrderController::class, 'index']);
        Route::get('orders/{order}', [OrderController::class, 'show']);
        Route::get('orders/{order}/status', [OrderController::class, 'status']);
        Route::post('orders/{order}/payments/intent', [PaymentController::class, 'initiate']);
        Route::get('orders/{order}/payment', [PaymentController::class, 'show']);
        Route::post('service-requests', [CustomerServiceRequestController::class, 'store']);
        Route::get('service-requests', [CustomerServiceRequestController::class, 'index']);
        Route::get('service-requests/{serviceRequest}', [CustomerServiceRequestController::class, 'show']);
        Route::get('service-requests/{serviceRequest}/status', [CustomerServiceRequestController::class, 'status']);
        Route::put('service-requests/{serviceRequest}/confirm', [CustomerServiceRequestController::class, 'confirm']);
        Route::post('chat/open', [ChatController::class, 'open']);
        Route::get('chat/unread-count', [MetaController::class, 'unreadChats']);
        Route::get('chat/{thread}', [ChatController::class, 'show']);
        Route::post('chat/{thread}/messages', [ChatController::class, 'storeMessage']);
        Route::get('chatbot/history', [ChatbotController::class, 'history']);
        Route::post('chatbot', [ChatbotController::class, 'store'])->middleware('throttle:chatbot');
        Route::get('complaints', [ComplaintController::class, 'index']);
        Route::post('complaints', [ComplaintController::class, 'store']);
        Route::get('complaints/{complaint}', [ComplaintController::class, 'show']);
        Route::get('complaints/{complaint}/status', [ComplaintController::class, 'status']);
        Route::get('notifications', [NotificationController::class, 'index']);
        Route::put('notifications/{notification}/read', [NotificationController::class, 'read']);
        Route::put('notifications/read-all', [NotificationController::class, 'readAll']);
        Route::delete('notifications/{notification}', [NotificationController::class, 'destroy']);
        Route::delete('notifications', [NotificationController::class, 'destroyAll']);
        Route::post('uploads', [UploadController::class, 'store']);
        Route::get('notifications/unread-count', [MetaController::class, 'unreadNotifications']);
        Route::post('devices', [DeviceController::class, 'upsert']);
        Route::put('devices/{device}/revoke', [DeviceController::class, 'revoke']);
        Route::post('devices/revoke-token', [DeviceController::class, 'revokeByToken']);
        Route::apiResource('addresses', AddressController::class)->except(['show']);
        Route::put('addresses/{address}/default', [AddressController::class, 'setDefault']);
        Route::get('reviews/mine', [ReviewController::class, 'myReviews']);
        Route::post('reviews', [ReviewController::class, 'store']);
        Route::put('reviews/{review}', [ReviewController::class, 'update']);
        Route::delete('reviews/{review}', [ReviewController::class, 'destroy']);
        Route::get('review-eligibility', [ReviewController::class, 'eligibility']);
    });
});

Route::prefix('vendor')->group(function (): void {
    Route::post('register', [VendorAuthController::class, 'register'])->middleware('throttle:auth');
    Route::post('login', [VendorAuthController::class, 'login'])->middleware('throttle:auth');
    Route::post('onboarding/login', [VendorOnboardingController::class, 'onboardingLogin'])->middleware('throttle:auth');
    Route::get('onboarding/requirements', [VendorOnboardingController::class, 'requirements']);
    Route::post('forgot-password', [VendorAuthController::class, 'forgotPassword'])->middleware('throttle:auth');
    Route::post('verify-reset-code', [VendorAuthController::class, 'verifyResetCode'])->middleware('throttle:auth');
    Route::post('reset-password', [VendorAuthController::class, 'resetPassword'])->middleware('throttle:auth');

    Route::middleware(['auth:sanctum', 'vendor.onboarding'])->group(function (): void {
        Route::get('me', [VendorAuthController::class, 'me']);
        Route::post('logout', [VendorAuthController::class, 'logout']);
        Route::post('uploads', [VendorUploadController::class, 'store']);

        Route::prefix('onboarding')->group(function (): void {
            Route::get('status', [VendorOnboardingController::class, 'status']);
            Route::post('contact/send-otp', [VendorOnboardingController::class, 'sendContactOtp']);
            Route::post('contact/verify-otp', [VendorOnboardingController::class, 'verifyContactOtp']);
            Route::put('business-type', [VendorOnboardingController::class, 'updateBusinessType']);
            Route::put('business-info', [VendorOnboardingController::class, 'updateBusinessInfo']);
            Route::put('representative', [VendorOnboardingController::class, 'updateRepresentative']);
            Route::get('documents', [VendorOnboardingController::class, 'documents']);
            Route::post('documents', [VendorOnboardingController::class, 'uploadDocument']);
            Route::get('documents/{document}/download', [VendorOnboardingController::class, 'downloadDocument']);
            Route::delete('documents/{document}', [VendorOnboardingController::class, 'deleteDocument']);
            Route::put('store-setup', [VendorOnboardingController::class, 'updateStoreSetup']);
            Route::put('operations', [VendorOnboardingController::class, 'updateOperations']);
            Route::put('financial', [VendorOnboardingController::class, 'updateFinancial']);
            Route::post('category-qualifications', [VendorOnboardingController::class, 'storeCategoryQualification']);
            Route::post('submit', [VendorOnboardingController::class, 'submit']);
        });
    });

    Route::middleware(['auth:sanctum', 'role:vendor'])->group(function (): void {
        Route::get('profile', [VendorAccountController::class, 'profile']);
        Route::put('profile', [VendorAccountController::class, 'updateProfile']);
        Route::get('store-settings', [VendorAccountController::class, 'storeSettings']);
        Route::put('store-settings', [VendorAccountController::class, 'updateStoreSettings']);
        Route::put('change-password', [VendorAccountController::class, 'changePassword']);
        Route::get('wallet', [VendorAccountController::class, 'wallet']);
        Route::post('wallet/withdrawals', [VendorAccountController::class, 'requestWithdrawal']);
        Route::get('reports/summary', [VendorAccountController::class, 'report']);
        Route::get('account/report', [VendorAccountController::class, 'report']);
        Route::get('reports', [VendorReportsController::class, 'index']);
        Route::get('reports/export', [VendorReportsController::class, 'export']);
        Route::get('reports/print', [VendorReportsController::class, 'printableSummary']);
        Route::get('dashboard', [VendorDashboardController::class, 'index']);
        Route::get('orders', [VendorOrderController::class, 'index']);
        Route::get('orders/{order}', [VendorOrderController::class, 'show']);
        Route::get('orders/{order}/packing-slip', [VendorOrderController::class, 'packingSlip']);
        Route::put('orders/{order}/status', [VendorOrderController::class, 'updateStatus']);
        Route::get('service-requests', [VendorServiceRequestController::class, 'index']);
        Route::get('service-requests/{serviceRequest}', [VendorServiceRequestController::class, 'show']);
        Route::put('service-requests/{serviceRequest}/status', [VendorServiceRequestController::class, 'updateStatus']);
        Route::post('service-requests/{serviceRequest}/quote', [VendorServiceRequestController::class, 'submitQuote']);
        Route::post('service-requests/{serviceRequest}/reports', [VendorServiceRequestController::class, 'storeVisitReport']);

        Route::get('inventory', [VendorInventoryController::class, 'index']);
        Route::get('inventory/locations', [VendorInventoryController::class, 'locations']);
        Route::post('inventory/locations', [VendorInventoryController::class, 'storeLocation']);
        Route::put('inventory/locations/{location}', [VendorInventoryController::class, 'updateLocation']);
        Route::get('inventory/movements', [VendorInventoryController::class, 'movements']);
        Route::post('inventory/adjustments', [VendorInventoryController::class, 'adjust']);
        Route::get('inventory/export', [VendorInventoryController::class, 'exportCsv']);
        Route::post('inventory/import', [VendorInventoryController::class, 'importCsv']);

        Route::get('rfqs', [VendorQuotationController::class, 'rfqs']);
        Route::get('rfqs/{quoteRequest}', [VendorQuotationController::class, 'showRfq']);
        Route::post('rfqs/{quoteRequest}/quotations', [VendorQuotationController::class, 'store']);
        Route::get('quotations', [VendorQuotationController::class, 'index']);
        Route::get('quotations/{quotation}', [VendorQuotationController::class, 'show']);

        Route::get('returns', [VendorReturnController::class, 'index']);
        Route::get('returns/{productReturn}', [VendorReturnController::class, 'show']);
        Route::put('returns/{productReturn}/decision', [VendorReturnController::class, 'decide']);
        Route::post('returns/{productReturn}/inspect', [VendorReturnController::class, 'inspectAndComplete']);

        Route::get('chatbot/history', [VendorChatbotController::class, 'history']);
        Route::post('chatbot', [VendorChatbotController::class, 'store'])->middleware('throttle:chatbot');
        Route::get('chat', [VendorChatController::class, 'index']);
        Route::get('chat/{thread}', [VendorChatController::class, 'show']);
        Route::post('chat/{thread}/messages', [VendorChatController::class, 'storeMessage']);
        Route::get('notifications', [VendorNotificationController::class, 'index']);
        Route::get('notifications/unread-count', [VendorNotificationController::class, 'unreadCount']);
        Route::put('notifications/{notification}/read', [VendorNotificationController::class, 'read']);
        Route::put('notifications/read-all', [VendorNotificationController::class, 'readAll']);
        Route::get('complaints', [VendorComplaintController::class, 'index']);
        Route::get('complaints/{complaint}', [VendorComplaintController::class, 'show']);
        Route::get('complaints/{complaint}/status', [VendorComplaintController::class, 'status']);
        Route::get('products', [VendorProductController::class, 'index']);
        Route::post('products', [VendorProductController::class, 'store']);
        Route::get('products/{product}', [VendorProductController::class, 'show']);
        Route::put('products/{product}', [VendorProductController::class, 'update']);
        Route::post('products/{product}/duplicate', [VendorProductController::class, 'duplicate']);
        Route::delete('products/{product}', [VendorProductController::class, 'destroy']);
        Route::put('products/{product}/visibility', [VendorProductController::class, 'visibility']);
        Route::get('services', [VendorServiceController::class, 'index']);
        Route::post('services', [VendorServiceController::class, 'store']);
        Route::get('services/{service}', [VendorServiceController::class, 'show']);
        Route::put('services/{service}', [VendorServiceController::class, 'update']);
        Route::delete('services/{service}', [VendorServiceController::class, 'destroy']);
        Route::put('services/{service}/availability', [VendorServiceController::class, 'availability']);
    });
});

