<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class TenantController extends Controller
{
    /**
     * Menampilkan profil tenant milik user yang sedang login.
     */
    public function show(Request $request): JsonResponse
    {
        $tenant = $request->user()->tenant;

        if (!$tenant) {
            return response()->json([
                'success' => false,
                'message' => 'Profil tenant belum dibuat.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Profil tenant berhasil ditemukan.',
            'data' => $tenant,
        ]);
    }

    /**
     * Membuat profil tenant baru.
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user->tenant()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Akun ini sudah memiliki profil tenant.',
            ], 409);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'address' => ['required', 'string'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
        ]);

        $tenant = $user->tenant()->create($validated);

        return response()->json([
            'success' => true,
            'message' => 'Profil tenant berhasil dibuat.',
            'data' => $tenant,
        ], 201);
    }

    /**
     * Memperbarui profil tenant milik user yang sedang login.
     */
    public function update(Request $request): JsonResponse
    {
        $tenant = $request->user()->tenant;

        if (!$tenant) {
            return response()->json([
                'success' => false,
                'message' => 'Profil tenant belum dibuat.',
            ], 404);
        }

        $validated = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:255'],
            'address' => ['sometimes', 'required', 'string'],
            'latitude' => ['sometimes', 'nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['sometimes', 'nullable', 'numeric', 'between:-180,180'],
        ]);

        $tenant->update($validated);

        return response()->json([
            'success' => true,
            'message' => 'Profil tenant berhasil diperbarui.',
            'data' => $tenant->fresh(),
        ]);
    }
}
