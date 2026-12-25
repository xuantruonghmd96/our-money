import 'package:material_ui/material_ui.dart';

import '../auth/session_controller.dart';
import '../l10n/app_localizations.dart';
import 'ledger_ui.dart';

class SignInPage extends StatelessWidget {
  const SignInPage({super.key, required this.session});

  final SessionController session;

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final localRecovery = !session.ready || session.signingOut;
    final problem = session.problem;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LedgerAvatar(asset: 'basic.wallet', size: 48),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    copy.appTitle,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  if (!localRecovery) Text(copy.signInOnline),
                  if (problem != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(sessionProblemMessage(copy, problem)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (session.busy || (localRecovery && problem == null))
                    Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: session.signingOut
                            ? copy.signingOut
                            : copy.sessionLoading,
                      ),
                    )
                  else if (localRecovery)
                    FilledButton(
                      onPressed: session.restore,
                      child: Text(copy.sessionRetry),
                    )
                  else
                    GoogleSignInButton(onPressed: session.signIn),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Image.asset('assets/google-g.png', width: 18, height: 18),
    label: Text(context.copy.signInGoogle, textAlign: TextAlign.center),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    ),
  );
}

String sessionProblemMessage(AppLocalizations copy, SessionProblem problem) =>
    switch (problem) {
      SessionProblem.unavailable => copy.signInUnavailable,
      SessionProblem.offline => copy.signInOffline,
      SessionProblem.emailProof => copy.signInEmailProof,
      SessionProblem.registrationClosed => copy.signInRegistrationClosed,
      SessionProblem.accountConflict => copy.signInAccountConflict,
      SessionProblem.anotherAccount => copy.signInSameAccount,
      SessionProblem.signIn => copy.signInFailed,
      SessionProblem.storage => copy.sessionStorageFailed,
      SessionProblem.signOut => copy.signOutFailed,
    };
