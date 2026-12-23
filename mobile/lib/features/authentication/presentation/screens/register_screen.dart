import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscure = true;

  /// Why the last attempt failed; cleared as soon as the user edits the form.
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);
    final success = await ref.read(authControllerProvider.notifier).register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    if (!success && mounted) {
      setState(() => _error = ref.read(authControllerProvider).error ?? 'Registration failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return AuthScaffold(
      title: 'Join Yatrix',
      subtitle: 'Create your profile and start discovering rides, treks and hikes near you.',
      showBack: true,
      footer: AuthSwitchPrompt(
        prompt: 'Already have an account?',
        action: 'Log In',
        onPressed: () => context.pop(),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Full name',
              hint: 'Alex Shrestha',
              controller: _nameController,
              validator: (v) => Validators.required(v, field: 'Name'),
              onChanged: _clearError,
              prefixIcon: const Icon(Icons.person_outline_rounded),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Email',
              hint: 'you@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              onChanged: _clearError,
              prefixIcon: const Icon(Icons.mail_outline_rounded),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Password',
              hint: 'At least 8 characters',
              controller: _passwordController,
              obscureText: _obscure,
              validator: Validators.newPassword,
              onChanged: _clearError,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Confirm password',
              hint: 'Re-enter your password',
              controller: _confirmController,
              obscureText: _obscure,
              validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
              onChanged: _clearError,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
            ),
            if (_error != null) ...[
              const SizedBox(height: 20),
              AuthErrorBanner(message: _error!),
            ],
            const SizedBox(height: 26),
            AppButton(label: 'Create Account', onPressed: _submit, isLoading: authState.isLoading),
          ],
        ),
      ),
    );
  }
}
