import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../domain/services/auth_validators.dart';
import '../providers/auth_notifier.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegisterMode = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final controller = ref.read(authStateProvider.notifier);
    if (_isRegisterMode) {
      await controller.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        displayName: _nameController.text,
      );
    } else {
      await controller.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }

  Future<void> _continueAsGuest() async {
    await ref.read(authStateProvider.notifier).continueAsGuest();
    if (mounted) {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final canPop = context.canPop();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isRegisterMode ? 'Daftar Akun' : 'Masuk'),
        automaticallyImplyLeading: canPop,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.task_alt,
                      size: 56,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Activity Tracker',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Simpan aktivitas offline atau sinkronkan antar perangkat.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 24),
                    SegmentedButton<bool>(
                      key: const Key('auth_mode_toggle'),
                      segments: const [
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('Masuk'),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('Daftar'),
                        ),
                      ],
                      selected: {_isRegisterMode},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _isRegisterMode = selection.first;
                        });
                        ref.read(authStateProvider.notifier).clearMessages();
                      },
                    ),
                    const SizedBox(height: 16),
                    if (!authState.isConfigured)
                      Card(
                        key: const Key('supabase_unconfigured_banner'),
                        color: colorScheme.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.cloud_off_outlined,
                                color: colorScheme.onSecondaryContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Konfigurasi Supabase belum diisi. Kamu tetap bisa menggunakan aplikasi dalam mode offline atau menjalankan dengan --dart-define.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: colorScheme.onSecondaryContainer,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (authState.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        authState.errorMessage!,
                        key: const Key('auth_error_text'),
                        style: TextStyle(color: colorScheme.error),
                      ),
                    ],
                    if (authState.infoMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        authState.infoMessage!,
                        key: const Key('auth_info_text'),
                        style: TextStyle(color: colorScheme.primary),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (_isRegisterMode) ...[
                      TextFormField(
                        key: const Key('auth_name_field'),
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nama Tampilan (opsional)',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: AuthValidators.validateDisplayName,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const Key('auth_email_field'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: AuthValidators.validateEmail,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('auth_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          tooltip: _obscurePassword
                              ? 'Tampilkan kata sandi'
                              : 'Sembunyikan kata sandi',
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      validator: AuthValidators.validatePassword,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const Key('auth_submit_button'),
                      onPressed:
                          authState.isSubmitting ? null : _submit,
                      child: authState.isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isRegisterMode ? 'Buat Akun' : 'Masuk'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('continue_guest_button'),
                      onPressed:
                          authState.isSubmitting ? null : _continueAsGuest,
                      icon: const Icon(Icons.offline_bolt_outlined),
                      label: const Text('Lanjut Tanpa Akun (Offline)'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
