<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\CashTransaction;
use Illuminate\Http\Request;

class CashController extends Controller
{
    // Menampilkan riwayat transaksi kas tenant
    public function index(Request $request)
    {
        $tenant = $request->user()->tenant;

        if (!$tenant) {
            return response()->json([
                'success' => false,
                'message' => 'Data tenant tidak ditemukan.',
            ], 404);
        }

        $transactions = $tenant->cashTransactions()
            ->latest('transaction_date')
            ->latest('id')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Riwayat transaksi kas berhasil diambil.',
            'data' => $transactions,
        ]);
    }

    // Menambahkan pengeluaran manual
    public function storeExpense(Request $request)
    {
        $tenant = $request->user()->tenant;

        if (!$tenant) {
            return response()->json([
                'success' => false,
                'message' => 'Data tenant tidak ditemukan.',
            ], 404);
        }

        $validated = $request->validate([
            'category' => 'required|string|max:255',
            'description' => 'nullable|string',
            'amount' => 'required|numeric|gt:0',
            'transaction_date' => 'required|date',
        ]);

        $transaction = $tenant->cashTransactions()->create([
            'type' => 'expense',
            'category' => $validated['category'],
            'description' => $validated['description'] ?? null,
            'amount' => $validated['amount'],
            'transaction_date' => $validated['transaction_date'],
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Pengeluaran berhasil dicatat.',
            'data' => $transaction,
        ], 201);
    }

    // Menampilkan ringkasan kas tenant
    public function summary(Request $request)
    {
        $tenant = $request->user()->tenant;

        if (!$tenant) {
            return response()->json([
                'success' => false,
                'message' => 'Data tenant tidak ditemukan.',
            ], 404);
        }

        $query = $tenant->cashTransactions();

        if ($request->filled('start_date')) {
            $request->validate([
                'start_date' => 'required|date',
            ]);

            $query->whereDate(
                'transaction_date',
                '>=',
                $request->start_date
            );
        }

        if ($request->filled('end_date')) {
            $request->validate([
                'end_date' => 'required|date',
            ]);

            $query->whereDate(
                'transaction_date',
                '<=',
                $request->end_date
            );
        }

        $income = (clone $query)
            ->where('type', 'income')
            ->sum('amount');

        $expense = (clone $query)
            ->where('type', 'expense')
            ->sum('amount');

        return response()->json([
            'success' => true,
            'message' => 'Ringkasan kas berhasil diambil.',
            'data' => [
                'total_income' => $income,
                'total_expense' => $expense,
                'balance' => $income - $expense,
            ],
        ]);
    }
}
