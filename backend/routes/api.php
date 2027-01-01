<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CashController;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\TenantController;
use Illuminate\Support\Facades\Route;

// Health Check
Route::get('/health', function () {
    return response()->json([
        'status' => 'ok',
        'app' => 'ReBite API',
    ]);
});

// Authentication - Public Routes
Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

// Protected Routes
Route::middleware('auth:sanctum')->group(function () {

    // Authentication
    Route::post('/logout', [AuthController::class, 'logout']);

    // User Profile
    Route::get('/profile', [ProfileController::class, 'show']);
    Route::put('/profile', [ProfileController::class, 'update']);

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

    // Tenant Cash Notes
    Route::get('/tenant/cash', [CashController::class, 'index']);
    Route::post('/tenant/cash/expenses', [CashController::class, 'storeExpense']);
    Route::get('/tenant/cash/summary', [CashController::class, 'summary']);

});
