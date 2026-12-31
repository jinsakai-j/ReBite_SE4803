<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\PersonalAccessToken;
use Tests\TestCase;

class AuthProfileTest extends TestCase
{
    use RefreshDatabase;

    public function test_register_berhasil(): void
    {
        $response = $this->postJson('/api/register', [
            'name' => 'Budi Pembeli',
            'email' => 'budi@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
            'role' => 'pembeli',
        ]);

        $response->assertStatus(201)
            ->assertJsonPath('message', 'Registrasi berhasil.')
            ->assertJsonPath('data.user.name', 'Budi Pembeli')
            ->assertJsonPath('data.user.email', 'budi@example.com')
            ->assertJsonPath('data.user.role', 'pembeli')
            ->assertJsonPath('data.user.phone', null)
            ->assertJsonPath('data.user.address', null)
            ->assertJsonPath('data.user.photo_path', null)
            ->assertJsonStructure([
                'message',
                'data' => [
                    'user' => ['id', 'name', 'email', 'role', 'phone', 'address', 'photo_path'],
                    'token',
                ],
            ]);

        $this->assertDatabaseHas('users', [
            'email' => 'budi@example.com',
            'role' => 'pembeli',
        ]);

        $user = User::where('email', 'budi@example.com')->first();
        $this->assertNotNull($user);
        $this->assertNotSame('password123', $user->password);
    }

    public function test_register_email_duplikat_ditolak(): void
    {
        User::factory()->create([
            'email' => 'duplikat@example.com',
        ]);

        $response = $this->postJson('/api/register', [
            'name' => 'User Lain',
            'email' => 'duplikat@example.com',
            'password' => 'password123',
            'password_confirmation' => 'password123',
            'role' => 'penjual',
        ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['email']);
    }

    public function test_login_berhasil(): void
    {
        $user = User::factory()->create([
            'email' => 'login@example.com',
            'password' => 'password123',
            'role' => 'penjual',
        ]);

        $response = $this->postJson('/api/login', [
            'email' => 'login@example.com',
            'password' => 'password123',
        ]);

        $response->assertStatus(200)
            ->assertJsonPath('message', 'Login berhasil.')
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.email', 'login@example.com')
            ->assertJsonPath('data.user.role', 'penjual')
            ->assertJsonStructure([
                'message',
                'data' => [
                    'user' => ['id', 'name', 'email', 'role', 'phone', 'address', 'photo_path'],
                    'token',
                ],
            ]);
    }

    public function test_login_password_salah_ditolak(): void
    {
        User::factory()->create([
            'email' => 'salah@example.com',
            'password' => 'password123',
        ]);

        $response = $this->postJson('/api/login', [
            'email' => 'salah@example.com',
            'password' => 'password-salah',
        ]);

        $response->assertStatus(401)
            ->assertJson([
                'message' => 'Email atau password salah.',
            ]);

        $response->assertJsonMissingPath('data.token');
        $response->assertJsonMissingPath('data.user');
        $this->assertStringNotContainsString('password123', (string) $response->getContent());
    }

    public function test_endpoint_profil_tanpa_token_ditolak(): void
    {
        $response = $this->getJson('/api/profile');

        $response->assertStatus(401)
            ->assertJson([
                'message' => 'Unauthenticated.',
            ]);
    }

    public function test_mengambil_profil_dengan_token_berhasil(): void
    {
        $user = User::factory()->create([
            'role' => 'pembeli',
            'phone' => '08123456789',
            'address' => 'Jl. Contoh No. 1',
            'photo_path' => 'photos/user-1.jpg',
        ]);

        $token = $user->createToken('auth_token')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/profile');

        $response->assertStatus(200)
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.name', $user->name)
            ->assertJsonPath('data.user.email', $user->email)
            ->assertJsonPath('data.user.role', 'pembeli')
            ->assertJsonPath('data.user.phone', '08123456789')
            ->assertJsonPath('data.user.address', 'Jl. Contoh No. 1')
            ->assertJsonPath('data.user.photo_path', 'photos/user-1.jpg');
    }

    public function test_update_profil_pengguna_berhasil(): void
    {
        $user = User::factory()->create([
            'name' => 'Nama Lama',
            'email' => 'lama@example.com',
            'role' => 'pembeli',
            'phone' => null,
            'address' => null,
            'photo_path' => 'photos/lama.jpg',
        ]);

        $token = $user->createToken('auth_token')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->putJson('/api/profile', [
                'name' => 'Nama Baru',
                'email' => 'baru@example.com',
                'phone' => '08999999999',
                'address' => 'Alamat Baru',
            ]);

        $response->assertStatus(200)
            ->assertJsonPath('message', 'Profil berhasil diperbarui.')
            ->assertJsonPath('data.user.id', $user->id)
            ->assertJsonPath('data.user.name', 'Nama Baru')
            ->assertJsonPath('data.user.email', 'baru@example.com')
            ->assertJsonPath('data.user.role', 'pembeli')
            ->assertJsonPath('data.user.phone', '08999999999')
            ->assertJsonPath('data.user.address', 'Alamat Baru')
            ->assertJsonPath('data.user.photo_path', 'photos/lama.jpg');

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Nama Baru',
            'email' => 'baru@example.com',
            'phone' => '08999999999',
            'address' => 'Alamat Baru',
            'photo_path' => 'photos/lama.jpg',
            'role' => 'pembeli',
        ]);
    }

    public function test_pengguna_tidak_bisa_mengganti_role_melalui_profil(): void
    {
        $user = User::factory()->create([
            'role' => 'pembeli',
        ]);

        $token = $user->createToken('auth_token')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->putJson('/api/profile', [
                'name' => $user->name,
                'email' => $user->email,
                'role' => 'penjual',
            ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['role']);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'role' => 'pembeli',
        ]);
    }

    public function test_pengguna_tidak_bisa_mengubah_photo_path_melalui_profil(): void
    {
        $user = User::factory()->create([
            'role' => 'pembeli',
            'photo_path' => 'photos/asli.jpg',
        ]);

        $token = $user->createToken('auth_token')->plainTextToken;

        $response = $this->withHeader('Authorization', 'Bearer '.$token)
            ->putJson('/api/profile', [
                'name' => $user->name,
                'email' => $user->email,
                'photo_path' => 'photos/jahat.jpg',
            ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['photo_path']);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'photo_path' => 'photos/asli.jpg',
        ]);
    }

    public function test_logout_mencabut_token(): void
    {
        $user = User::factory()->create([
            'email' => 'logout@example.com',
            'password' => 'password123',
        ]);

        $loginResponse = $this->postJson('/api/login', [
            'email' => 'logout@example.com',
            'password' => 'password123',
        ]);

        $loginResponse->assertStatus(200);
        $token = $loginResponse->json('data.token');
        $this->assertNotEmpty($token);

        $logoutResponse = $this->withHeader('Authorization', 'Bearer '.$token)
            ->postJson('/api/logout');

        $logoutResponse->assertStatus(200)
            ->assertJson([
                'message' => 'Logout berhasil.',
            ]);

        $this->assertDatabaseCount('personal_access_tokens', 0);

        $this->app['auth']->forgetGuards();

        $profileResponse = $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/profile');

        $profileResponse->assertStatus(401);
    }

    public function test_endpoint_health_tetap_berjalan(): void
    {
        $response = $this->getJson('/api/health');

        $response->assertStatus(200)
            ->assertJson([
                'status' => 'ok',
                'app' => 'ReBite API',
            ]);
    }
}
