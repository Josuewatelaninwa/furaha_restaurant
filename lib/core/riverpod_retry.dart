/// Riverpod 3 relance automatiquement un provider qui échoue (plusieurs
/// essais espacés). Dans cette app, on préfère montrer l'erreur tout de
/// suite avec un bouton « Réessayer » : l'utilisateur sait ce qui se passe.
///
/// À passer au paramètre `retry` de ProviderScope (main.dart et tests).
/// Renvoyer `null` signifie « ne pas réessayer ».
Duration? noAutomaticRetry(int retryCount, Object error) => null;
