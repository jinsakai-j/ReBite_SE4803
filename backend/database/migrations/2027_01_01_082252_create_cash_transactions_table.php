<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cash_transactions', function (Blueprint $table) {
            $table->id();

            $table->foreignId('tenant_id')
                ->constrained('tenants')
                ->cascadeOnDelete();

            $table->enum('type', ['income', 'expense']);

            $table->string('category');
            $table->string('description')->nullable();

            $table->decimal('amount', 12, 2);

            $table->unsignedBigInteger('reference_id')->nullable();

            $table->date('transaction_date');

            $table->timestamps();

            $table->index(['tenant_id', 'transaction_date']);
            $table->index(['tenant_id', 'type']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cash_transactions');
    }
};
