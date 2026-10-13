import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/auth/auth_scaffold.dart';
import '../../widgets/auth/google_glyph.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';
import 'login_screen.dart';
import 'google_auth_webview_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // Step 2 OTP flow
  bool _isVerificationRequested = false;
  final List<TextEditingController> _otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    for (var c in _otpControllers) {
      c.dispose();
    }
    for (var f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _handleBack() {
    if (_isVerificationRequested) {
      setState(() => _isVerificationRequested = false);
    } else {
      Navigator.pop(context);
    }
  }

  int _calculatePasswordStrength(String password) {
    if (password.isEmpty) return 0;
    int strength = 0;
    if (password.length >= 8) strength++;
    if (password.contains(RegExp(r'[A-Z]'))) strength++;
    if (password.contains(RegExp(r'[0-9]'))) strength++;
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength++;
    return strength;
  }

  Widget _buildPasswordStrengthIndicator() {
    final strength = _calculatePasswordStrength(_passwordController.text);
    const labels = <String>['Weak', 'Fair', 'Good', 'Strong'];
    const colors = <Color>[
      AppColors.border,
      AppColors.error,
      AppColors.blueLight,
      AppColors.success,
    ];
    final color = strength > 0 ? colors[strength] : AppColors.border;

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 4; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                    decoration: BoxDecoration(
                      color: i <= strength ? color : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            strength > 0
                ? 'Strength: ${labels[strength - 1]}'
                : 'Password strength',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 11,
              color: strength > 0 ? color : AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _handleRequestCode() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.requestSignupVerification(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _isVerificationRequested = true;
      });
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _otpFocusNodes[0].requestFocus();
      });
    }
  }

  void _handleVerifyCode() async {
    final code = _otpControllers.map((c) => c.text.trim()).join();
    if (code.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the complete 6-digit code'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.verifySignup(
      email: _emailController.text,
      code: code,
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account created successfully. Welcome to IT Store.'),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return AuthScaffold(
      onBack: _handleBack,
      centerContent: _isVerificationRequested,
      titleLead: _isVerificationRequested ? 'Verify' : 'Create',
      titleTrail: _isVerificationRequested ? 'email' : 'account',
      subtitle: _isVerificationRequested
          ? 'Enter the 6-digit code we sent to ${_emailController.text}.'
          : 'One account for your orders, bag and wishlist.',
      footer: _isVerificationRequested ? null : _buildFooter(context),
      child: _isVerificationRequested
          ? _buildOtpVerificationStep(auth)
          : _buildRegistrationForm(auth),
    );
  }

  Widget _buildRegistrationForm(AuthProvider auth) {
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (auth.errorMessage != null) ...[
              AuthErrorBanner(message: auth.errorMessage!),
              const SizedBox(height: AppSpacing.base),
            ],

            _buildSectionTitle('Your name'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _firstNameController,
                    label: 'First name',
                    hintText: 'Zeeshan',
                    autofillHints: const [AutofillHints.givenName],
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    validator: (v) =>
                        Validators.validateRequired(v, 'First Name'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: CustomTextField(
                    controller: _lastNameController,
                    label: 'Last name',
                    hintText: 'Tahir',
                    autofillHints: const [AutofillHints.familyName],
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    validator: (v) =>
                        Validators.validateRequired(v, 'Last Name'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            _buildSectionTitle('Account details'),
            CustomTextField(
              controller: _emailController,
              label: 'Email address',
              hintText: 'name@example.com',
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              prefixIcon: const Icon(
                Icons.email_outlined,
                size: 20,
                color: AppColors.textMuted,
              ),
              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
              validator: Validators.validateEmail,
            ),
            const SizedBox(height: AppSpacing.base),

            CustomTextField(
              controller: _passwordController,
              label: 'Password',
              hintText: 'Create a password',
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
              prefixIcon: const Icon(
                Icons.lock_outline_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
              onChanged: (_) => setState(() {}),
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    key: ValueKey<bool>(_obscurePassword),
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
              validator: Validators.validatePassword,
            ),
            _buildPasswordStrengthIndicator(),
            const SizedBox(height: AppSpacing.base),

            CustomTextField(
              controller: _confirmPasswordController,
              label: 'Confirm password',
              hintText: 'Re-enter password',
              obscureText: _obscureConfirmPassword,
              autofillHints: const [AutofillHints.newPassword],
              prefixIcon: const Icon(
                Icons.lock_outline_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
              suffixIcon: IconButton(
                tooltip: _obscureConfirmPassword
                    ? 'Show password'
                    : 'Hide password',
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    key: ValueKey<bool>(_obscureConfirmPassword),
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              textInputAction: TextInputAction.done,
              validator: Validators.validatePassword,
            ),
            const SizedBox(height: AppSpacing.lg),

            // The flow emails a verification code, so this step continues.
            CustomButton(
              text: 'Continue',
              onPressed: _handleRequestCode,
              isLoading: auth.isLoading,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              "We'll email you a verification code.",
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            const AuthOrDivider(),

            CustomButton(
              text: 'Continue with Google',
              isOutlined: true,
              textColor: AppColors.textPrimary,
              height: 52,
              borderRadius: 16,
              icon: const GoogleGlyph(size: 20),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const GoogleAuthWebViewScreen(),
                  ),
                );
                if (result == true && mounted) {
                  Navigator.pop(context);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpVerificationStep(AuthProvider auth) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (auth.errorMessage != null) ...[
          AuthErrorBanner(message: auth.errorMessage!),
          const SizedBox(height: AppSpacing.base),
        ],

        // 6 Digits OTP Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (index) {
            return SizedBox(
              width: 46,
              height: 56,
              child: TextFormField(
                controller: _otpControllers[index],
                focusNode: _otpFocusNodes[index],
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 1,
                textInputAction: index == 5
                    ? TextInputAction.done
                    : TextInputAction.next,
                autofillHints: const [AutofillHints.oneTimeCode],
                style: AppTypography.headingLarge,
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.surface,
                  errorStyle: AppTypography.bodySmall.copyWith(
                    color: AppColors.danger,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
                  ),
                ),
                onChanged: (val) {
                  if (val.isNotEmpty && index < 5) {
                    _otpFocusNodes[index + 1].requestFocus();
                  } else if (val.isEmpty && index > 0) {
                    _otpFocusNodes[index - 1].requestFocus();
                  }
                },
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          "We'll email you a verification code.",
          style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
        ),
        const SizedBox(height: AppSpacing.xl),

        CustomButton(
          text: 'Verify & Create Account',
          onPressed: _handleVerifyCode,
          isLoading: auth.isLoading,
        ),
        const SizedBox(height: AppSpacing.xs),

        Center(
          child: TextButton(
            onPressed: () => _handleRequestCode(),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              foregroundColor: AppColors.primary,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
            ),
            child: Text(
              'Resend code',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(
        title,
        style: AppTypography.bodySmall.copyWith(
          color: AppColors.textMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Already have an account?', style: AppTypography.bodyMedium),
        TextButton(
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          },
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            foregroundColor: AppColors.primary,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
          ),
          child: Text(
            'Sign in',
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}
