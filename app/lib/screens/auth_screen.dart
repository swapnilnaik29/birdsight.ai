import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_tokens.dart';
import '../core/widgets/common_widgets.dart';
import '../state/app_state.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isSignup = false;
  bool _obscure = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(authProvider.notifier);
    if (_isSignup) {
      await notifier.signup(
        _nameCtrl.text.trim(),
        _emailCtrl.text.trim(),
        _passwordCtrl.text,
      );
    } else {
      await notifier.login(_emailCtrl.text.trim(), _passwordCtrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.glacier,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTokens.space6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppTokens.space3),
                        decoration: BoxDecoration(
                          color: AppColors.frost,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusMedium),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.air_rounded,
                          color: AppColors.arcticTealDark,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: AppTokens.space3),
                      Text(
                        'birdsight.ai',
                        style: theme.textTheme.displaySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space2),
                  Text(
                    'Discover. Listen. Explore.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.slate),
                  ),
                  const SizedBox(height: AppTokens.space6),
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space6),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius:
                          BorderRadius.circular(AppTokens.radiusCardLarge),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppTokens.subtleShadow,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _isSignup ? 'Create your field log' : 'Welcome back',
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isSignup
                                ? 'Save discoveries to your personal Birddex locally.'
                                : 'Sign in to continue tracking winter bird sightings.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppTokens.space5),
                          if (_isSignup) ...[
                            TextFormField(
                              controller: _nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Display name',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (v) => (v == null || v.trim().length < 2)
                                  ? 'Enter at least 2 characters.'
                                  : null,
                            ),
                            const SizedBox(height: AppTokens.space3),
                          ],
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                            validator: (v) =>
                                (v == null || !v.contains('@') || !v.contains('.'))
                                    ? 'Enter a valid email address.'
                                    : null,
                          ),
                          const SizedBox(height: AppTokens.space3),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (v) => (v == null || v.length < (_isSignup ? 8 : 1))
                                ? (_isSignup
                                    ? 'Use at least 8 characters.'
                                    : 'Enter your password.')
                                : null,
                          ),
                          if (auth.error != null) ...[
                            const SizedBox(height: AppTokens.space4),
                            ErrorStateCard(message: auth.error!),
                          ],
                          const SizedBox(height: AppTokens.space5),
                          ElevatedButton(
                            onPressed: auth.isLoading ? null : _submit,
                            child: auth.isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : Text(_isSignup ? 'Sign Up' : 'Log In'),
                          ),
                          const SizedBox(height: AppTokens.space3),
                          TextButton(
                            onPressed: auth.isLoading
                                ? null
                                : () => setState(() => _isSignup = !_isSignup),
                            child: Text(_isSignup
                                ? 'Already have an account? Log In'
                                : 'New to birdsight.ai? Create an account'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Center(
                    child: InkWell(
                      onTap: () => showServerConfigDialog(context, ref, baseUrl),
                      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.frost,
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusPill),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_rounded,
                                size: 16, color: AppColors.arcticTealDark),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Server: $baseUrl',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: AppColors.deepFjord),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.edit_outlined,
                                size: 14, color: AppColors.slate),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
