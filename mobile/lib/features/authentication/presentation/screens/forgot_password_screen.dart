import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../providers/auth_providers.dart';
import '../widgets/auth_scaffold.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  /// Opens straight on the "check your inbox" state for this address, as if
  /// the link had just been sent. For screenshots and tests.
  @visibleForTesting
  final String? sentTo;

  const ForgotPasswordScreen({super.key, this.sentTo});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _sent = false;

  /// Why the last attempt failed; cleared as soon as the user edits the email.
  String? _error;

  @override
  void initState() {
    super.initState();
    final sentTo = widget.sentTo;
    if (sentTo != null) {
      _emailController.text = sentTo;
      _sent = true;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _error = null);
    final success = await ref.read(authControllerProvider.notifier).sendPasswordReset(_emailController.text.trim());
    if (!mounted) return;
    setState(() {
      if (success) {
        _sent = true;
      } else {
        _error = ref.read(authControllerProvider).error ?? 'Something went wrong. Please try again.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    if (_sent) {
      return AuthScaffold(showBack: true, child: _buildSuccess(context));
    }
    return AuthScaffold(
      icon: Icons.lock_outline_rounded,
      title: 'Forgot your password?',
      subtitle: "Enter your account's email and we'll send you a reset link.",
      showBack: true,
      child: _buildForm(context, authState.isLoading),
    );
  }

  Widget _buildForm(BuildContext context, bool isLoading) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            prefixIcon: const Icon(Icons.mail_outline_rounded),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            AuthErrorBanner(message: _error!),
          ],
          const SizedBox(height: 24),
          AppButton(label: 'Send Reset Link', onPressed: _submit, isLoading: isLoading),
        ],
      ),
    );
  }

  Widget _buildSuccess(BuildContext context) {
    final tokens = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final email = _emailController.text.trim();
    final detailStyle = AppTextStyles.bodyMd.copyWith(color: tokens.textMuted, fontSize: 14, height: 1.5);

    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          const SizedBox(height: 40),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.4, -0.4),
                radius: 0.9,
                colors: [tokens.surface, tokens.primaryLight],
              ),
              boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 36, offset: Offset(0, 16), spreadRadius: -6)],
            ),
            child: Icon(
              Icons.mark_email_read_outlined,
              size: 50,
              color: isDark ? AppColors.primaryBright : AppColors.accent,
            ),
          ),
          const SizedBox(height: 28),
          Semantics(
            header: true,
            child: Text(
              'Check your inbox',
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 26),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'A reset link is on its way.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyLg.copyWith(color: tokens.textSecondary),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'We sent a password reset link to '),
                TextSpan(
                  text: email,
                  style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: ". It can take a minute; check your spam folder if it doesn't arrive."),
              ],
            ),
            textAlign: TextAlign.center,
            style: detailStyle,
          ),
          const SizedBox(height: 32),
          AppButton(label: 'Back to Log In', onPressed: () => Navigator.of(context).maybePop()),
        ],
      ),
    );
  }
}
