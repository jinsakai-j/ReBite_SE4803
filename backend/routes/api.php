<?php

use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\TenantController;
use Illuminate\Support\Facades\Route;

Route::get('/health', function () {
    return response()->json([
        'status' => 'ok',
        'app' => 'ReBite API',
    ]);
});

Route::middleware('auth:sanctum')->group(function () {
    // Tenant Profile
    Route::get('/tenant', [TenantController::class, 'show']);
    Route::post('/tenant', [TenantController::class, 'store']);
    Route::put('/tenant', [TenantController::class, 'update']);

    // Tenant Product Management
    Route::get('/tenant/products', [ProductController::class, 'index']);
    Route::post('/tenant/products', [ProductController::class, 'store']);
    Route::get('/tenant/products/{id}', [ProductController::class, 'show']);
    Route::put('/tenant/products/{id}', [ProductController::class, 'update']);
    Route::delete('/tenant/products/{id}', [ProductController::class, 'destroy']);
});
