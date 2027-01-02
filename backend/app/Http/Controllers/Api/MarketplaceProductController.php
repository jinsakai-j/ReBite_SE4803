<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MarketplaceProductController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Product::with('tenant')
            ->where('is_available', true)
            ->where('stock', '>', 0);

        if ($request->filled('search')) {
            $search = $request->search;

            $query->where('name', 'ilike', "%{$search}%");
        }

        if ($request->filled('category')) {
            $query->where('category', $request->category);
        }

        $products = $query->latest()->get();

        return response()->json([
            'success' => true,
            'message' => 'Katalog produk berhasil ditemukan.',
            'data' => $products,
        ]);
    }

    public function show(int $id): JsonResponse
    {
        $product = Product::with('tenant')
            ->where('is_available', true)
            ->where('stock', '>', 0)
            ->find($id);

        if (!$product) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan atau sudah tidak tersedia.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail produk berhasil ditemukan.',
            'data' => $product,
        ]);
    }
}
