import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:furaha_restaurant/app/theme/app_theme.dart';
import 'package:furaha_restaurant/app/widgets/brand_widgets.dart';
import 'package:furaha_restaurant/core/network/api_exception.dart';
import 'package:furaha_restaurant/features/auth/application/auth_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Écran de connexion du personnel (e-mail et mot de passe).
///
/// Après une connexion réussie, il n'y a rien à faire ici : le routeur voit
/// l'état « connecté » et ouvre l'espace correspondant au rôle.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  /// Clé du formulaire : permet de lancer la vérification des champs.
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;

  /// Message d'erreur général (identifiants invalides, réseau coupé…).
  String? _generalError;

  /// Erreurs renvoyées par le serveur pour un champ précis (réponse 422).
  String? _emailServerError;
  String? _passwordServerError;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'L’adresse e-mail est obligatoire.';
    }
    if (!_emailPattern.hasMatch(email)) {
      return 'L’adresse e-mail doit être valide.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Le mot de passe est obligatoire.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    setState(() {
      _generalError = null;
      _emailServerError = null;
      _passwordServerError = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    // Ferme le clavier pendant l'envoi.
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);

    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(email: _email.text, password: _password.text);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      final emailError = error.fieldError('email');
      final passwordError = error.fieldError('password');
      setState(() {
        _emailServerError = emailError;
        _passwordServerError = passwordError;
        // Pour une erreur de validation (422), seules les erreurs des champs
        // sont affichées : le message général de Laravel les répète.
        _generalError = (emailError == null && passwordError == null)
            ? error.message
            : null;
      });
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    // Raison de la déconnexion (session expirée, compte désactivé…).
    final info = auth is AuthUnauthenticated ? auth.message : null;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                // AutofillGroup : le gestionnaire de mots de passe du téléphone
                // peut remplir les champs. `cancel` : l'app ne propose jamais
                // d'enregistrer le mot de passe, car un téléphone peut être
                // partagé entre plusieurs membres du personnel.
                child: AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BrandLogo.compact(width: 120),
                      ),
                      const SizedBox(height: 24),
                      const KickerLabel('Espace personnel'),
                      const SizedBox(height: 8),
                      const TwoToneTitle(
                        lead: 'Bienvenue chez',
                        highlight: BrandTexts.appName,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Connectez-vous pour accéder à votre espace.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_generalError != null) ...[
                        _Notice(message: _generalError!, isError: true),
                        const SizedBox(height: 16),
                      ] else if (info != null) ...[
                        _Notice(message: info, isError: false),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _email,
                        enabled: !_submitting,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          labelText: 'Adresse e-mail',
                          prefixIcon: const Icon(Icons.mail_outline),
                          errorText: _emailServerError,
                        ),
                        validator: _validateEmail,
                        onChanged: (_) {
                          if (_emailServerError != null) {
                            setState(() => _emailServerError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !_submitting,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: 'Mot de passe',
                          prefixIcon: const Icon(Icons.lock_outline),
                          errorText: _passwordServerError,
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            tooltip: _obscurePassword
                                ? 'Afficher le mot de passe'
                                : 'Masquer le mot de passe',
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: _validatePassword,
                        onChanged: (_) {
                          if (_passwordServerError != null) {
                            setState(() => _passwordServerError = null);
                          }
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  semanticsLabel: 'Connexion en cours',
                                ),
                              )
                            : const Text('Se connecter'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // Le bandeau se cache quand le clavier est ouvert, pour laisser la
      // place au formulaire.
      bottomNavigationBar: keyboardOpen ? null : const BrandFooterBand(),
    );
  }
}

/// Encadré de message : erreur (fond teinté de rouge) ou information (fond
/// teinté de doré).
class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isError
        ? scheme.errorContainer
        : scheme.primaryContainer;
    final foreground = isError
        ? scheme.onErrorContainer
        : scheme.onPrimaryContainer;
    return Semantics(
      // Le lecteur d'écran annonce le message dès qu'il apparaît.
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppTheme.radius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isError ? Icons.error_outline : Icons.info_outline,
                color: foreground,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
