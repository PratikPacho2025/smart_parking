import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/services/user_profile_service.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../dashboard/home_dashboard_screen.dart';

enum AuthMode { login, signup }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  static const String route = '/auth';

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  AuthMode _mode = AuthMode.login;
  bool _isLoading = false;
  final UserProfileService _profileService = UserProfileService();

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (!_firebaseReady) {
      return;
    }
    final current = FirebaseAuth.instance.currentUser;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_syncUserProfile(user: current, action: 'auth.session_resume'));
        if (!mounted) {
          return;
        }
        Navigator.pushReplacementNamed(context, HomeDashboardScreen.route);
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_firebaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase is not configured yet. Add Firebase project config first.'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final auth = FirebaseAuth.instance;
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      if (_mode == AuthMode.login) {
        final credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          unawaited(_syncUserProfile(user: user, action: 'auth.login', email: email));
        }
      } else {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          unawaited(_syncUserProfile(user: user, action: 'auth.signup', email: email));
        }
      }

      if (!mounted) {
        return;
      }
      Navigator.pushReplacementNamed(context, HomeDashboardScreen.route);
    } on FirebaseAuthException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_authErrorMessage(e))),
      );
    } on FirebaseException catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_firebaseErrorMessage(e))),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Authentication failed: ${error.toString()}'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _authErrorMessage(FirebaseAuthException e) {
    return switch (e.code) {
      'invalid-email' => 'The email format is invalid.',
      'user-not-found' => 'No account found for this email.',
      'wrong-password' => 'Incorrect password.',
      'email-already-in-use' => 'This email is already registered.',
      'weak-password' => 'Password is too weak (minimum 6 characters).',
      'network-request-failed' => 'Network error. Check internet connection.',
      _ => e.message ?? 'Authentication error occurred.',
    };
  }

  String _firebaseErrorMessage(FirebaseException e) {
    return switch (e.code) {
      'permission-denied' => 'Firestore access denied. Check Firestore rules and user permissions.',
      'unavailable' => 'Firebase service is temporarily unavailable.',
      'not-found' => 'Requested Firebase data was not found.',
      _ => e.message ?? 'Firebase operation failed: ${e.code}',
    };
  }

  Future<void> _syncUserProfile({
    required User user,
    required String action,
    String? email,
  }) async {
    try {
      await _profileService.ensureUserProfile(user: user);
      await _profileService.logUserAction(
        action: action,
        metadata: {'email': email ?? user.email},
      );
    } catch (error) {
      debugPrint('Profile sync skipped: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _mode == AuthMode.login ? 'Welcome Back' : 'Create Account',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Access your smart parking dashboard securely.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SegmentedButton<AuthMode>(
                        segments: const [
                          ButtonSegment(value: AuthMode.login, label: Text('Login')),
                          ButtonSegment(value: AuthMode.signup, label: Text('Signup')),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (selection) {
                          setState(() {
                            _mode = selection.first;
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          hintText: 'name@example.com',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: (value) {
                          if (value == null || !value.contains('@')) {
                            return 'Enter a valid email address.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (value) {
                          if (value == null || value.length < 6) {
                            return 'Password must be at least 6 characters.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (!_firebaseReady) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: Colors.amber.withValues(alpha: 0.55)),
                          ),
                          child: const Text(
                            'Firebase not initialized. Configure Firebase (including Web) and restart app.',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      ElevatedButton(
                        onPressed: _isLoading ? null : _submit,
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                _mode == AuthMode.login ? 'Login' : 'Create Account',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}