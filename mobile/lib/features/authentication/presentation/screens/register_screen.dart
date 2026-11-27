import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_dimensions.dart';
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

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final success = await ref.read(authControllerProvider.notifier).register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ref.read(authControllerProvider).error ?? 'Registration failed')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return AuthScaffold(
      title: 'Join Yatrix',
      subtitle: 'Create your profile and start discovering rides, treks and hikes near you.',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Full name',
              hint: 'Alex Shrestha',
              controller: _nameController,
              validator: (v) => Validators.required(v, field: 'Name'),
              prefixIcon: const Icon(Icons.person_outline),
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            AppTextField(
              label: 'Email',
              hint: 'you@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              prefixIcon: const Icon(Icons.mail_outline),
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            AppTextField(
              label: 'Password',
              hint: 'At least 8 characters',
              controller: _passwordController,
              obscureText: _obscure,
              validator: Validators.newPassword,
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceMd),
            AppTextField(
              label: 'Confirm password',
              hint: 'Re-enter your password',
              controller: _confirmController,
              obscureText: _obscure,
              validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
            const SizedBox(height: AppDimensions.spaceLg),
            AppButton(label: 'Create Account', onPressed: _submit, isLoading: authState.isLoading),
            const SizedBox(height: AppDimensions.spaceSm),
            // Wraps rather than overflowing with large text sizes.
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Already have an account?'),
                TextButton(onPressed: () => context.pop(), child: const Text('Log In')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
