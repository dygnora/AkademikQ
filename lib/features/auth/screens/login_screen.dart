import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/validators/app_validators.dart';
import '../controllers/login_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  late final AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(loginControllerProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginControllerProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          _AnimatedAcademicBackground(
            controller: _bgController,
            isDark: isDark,
          ),
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 8,
                  right: 12,
                  child: IconButton.filledTonal(
                    tooltip: isDark
                        ? 'Mode Terang (Day)'
                        : 'Mode Gelap (Night)',
                    onPressed: () =>
                        ref.read(themeModeProvider.notifier).toggle(),
                    icon: Icon(
                      isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                  ),
                ),
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 18 * (1 - value)),
                            child: child,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LoginBrandHeader(isDark: isDark),
                            const SizedBox(height: 22),
                            Card(
                              elevation: isDark ? 4 : 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.16),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Masuk ke Akun Staf',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Gunakan akun pewawancara atau admin yang terdaftar.',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      if (loginState.errorMessage != null) ...[
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: theme
                                                .colorScheme.errorContainer,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.error_outline,
                                                size: 18,
                                                color: theme.colorScheme
                                                    .onErrorContainer,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  loginState.errorMessage!,
                                                  style: TextStyle(
                                                    color: theme.colorScheme
                                                        .onErrorContainer,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                      TextFormField(
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        validator: AppValidators.email,
                                        decoration: const InputDecoration(
                                          labelText: 'Email',
                                          prefixIcon:
                                              Icon(Icons.email_outlined),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        onFieldSubmitted: (_) => _submit(),
                                        validator: AppValidators.password,
                                        decoration: InputDecoration(
                                          labelText: 'Kata Sandi',
                                          prefixIcon:
                                              const Icon(Icons.lock_outline),
                                          suffixIcon: IconButton(
                                            onPressed: () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
                                              });
                                            },
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                      .visibility_off_outlined,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      FilledButton.icon(
                                        onPressed: loginState.isLoading
                                            ? null
                                            : _submit,
                                        icon: loginState.isLoading
                                            ? const SizedBox(
                                                height: 18,
                                                width: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Icon(Icons.login_rounded),
                                        label: Text(
                                          loginState.isLoading
                                              ? 'Memproses...'
                                              : 'Masuk',
                                        ),
                                      ),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBrandHeader extends StatelessWidget {
  const _LoginBrandHeader({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD97706), Color(0xFFB45309)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD97706).withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(
            Icons.school_rounded,
            size: 40,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        RichText(
          text: TextSpan(
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: isDark ? Colors.white : const Color(0xFF3E2723),
            ),
            children: [
              const TextSpan(text: 'Akademik'),
              TextSpan(
                text: 'Q',
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppConstants.appSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _FloatingIconSpec {
  const _FloatingIconSpec({
    required this.icon,
    required this.xFactor,
    required this.yFactor,
    required this.size,
    required this.phase,
    required this.drift,
  });

  final IconData icon;
  final double xFactor;
  final double yFactor;
  final double size;
  final double phase;
  final double drift;
}

class _AnimatedAcademicBackground extends StatelessWidget {
  const _AnimatedAcademicBackground({
    required this.controller,
    required this.isDark,
  });

  final AnimationController controller;
  final bool isDark;

  static const _specs = [
    _FloatingIconSpec(
      icon: Icons.school_outlined,
      xFactor: 0.12,
      yFactor: 0.14,
      size: 44,
      phase: 0.0,
      drift: 16,
    ),
    _FloatingIconSpec(
      icon: Icons.menu_book_outlined,
      xFactor: 0.82,
      yFactor: 0.18,
      size: 38,
      phase: 1.2,
      drift: 14,
    ),
    _FloatingIconSpec(
      icon: Icons.assignment_turned_in_outlined,
      xFactor: 0.16,
      yFactor: 0.76,
      size: 40,
      phase: 2.3,
      drift: 18,
    ),
    _FloatingIconSpec(
      icon: Icons.analytics_outlined,
      xFactor: 0.85,
      yFactor: 0.72,
      size: 46,
      phase: 3.4,
      drift: 15,
    ),
    _FloatingIconSpec(
      icon: Icons.lightbulb_outline,
      xFactor: 0.50,
      yFactor: 0.08,
      size: 32,
      phase: 4.1,
      drift: 12,
    ),
    _FloatingIconSpec(
      icon: Icons.fact_check_outlined,
      xFactor: 0.74,
      yFactor: 0.88,
      size: 34,
      phase: 5.0,
      drift: 13,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gradientColors = isDark
        ? const [Color(0xFF141210), Color(0xFF231B11), Color(0xFF141210)]
        : const [Color(0xFFFFFBF5), Color(0xFFFEF3C7), Color(0xFFFFFBF5)];

    final iconColor = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
        : const Color(0xFFD97706).withValues(alpha: 0.13);

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final t = controller.value * 2 * math.pi;
                return Stack(
                  children: _specs.map((spec) {
                    final dx = math.sin(t + spec.phase) * spec.drift;
                    final dy = math.cos(t + spec.phase) * spec.drift;
                    final angle = math.sin(t + spec.phase) * 0.12;
                    return Positioned(
                      left: constraints.maxWidth * spec.xFactor + dx,
                      top: constraints.maxHeight * spec.yFactor + dy,
                      child: Transform.rotate(
                        angle: angle,
                        child: Icon(
                          spec.icon,
                          size: spec.size,
                          color: iconColor,
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
