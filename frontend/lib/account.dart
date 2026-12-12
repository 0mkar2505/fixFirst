import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<SupabaseClient?> configureAccounts() async {
  if (Uri.tryParse(_supabaseUrl)?.scheme != 'https' ||
      _publishableKey.isEmpty) {
    return null;
  }
  final supabase = await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _publishableKey,
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  return supabase.client;
}

typedef AccountPhone = ({String variantId, String? issueId, String name});

class AccountPanel extends StatelessWidget {
  const AccountPanel({
    super.key,
    required this.client,
    required this.apiBase,
    required this.selectedPhone,
    required this.onOpenPhone,
  });

  final SupabaseClient client;
  final String apiBase;
  final AccountPhone? selectedPhone;
  final ValueChanged<AccountPhone> onOpenPhone;

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: client.auth.onAuthStateChange,
    builder: (context, snapshot) {
      final user = client.auth.currentSession?.user;
      if (user == null) return const SizedBox.shrink();
      final apiUri = Uri.tryParse(apiBase);
      return _SavedPhonePanel(
        key: ValueKey(user.id),
        client: client,
        endpoint: apiUri?.scheme == 'https'
            ? Uri.parse('$apiBase/api/v1/profile/phone')
            : null,
        email: user.email,
        username: user.userMetadata?['username'] is String
            ? user.userMetadata!['username'] as String
            : null,
        selectedPhone: selectedPhone,
        onOpenPhone: onOpenPhone,
      );
    },
  );
}

class AccountAccessPage extends StatefulWidget {
  const AccountAccessPage({super.key, this.client});
  final SupabaseClient? client;

  @override
  State<AccountAccessPage> createState() => _AccountAccessPageState();
}

class _AccountAccessPageState extends State<AccountAccessPage> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _contact = TextEditingController();
  final _address = TextEditingController();
  final _scroll = ScrollController();
  String? _message;
  bool _busy = false;
  bool _signingUp = false;
  bool _showPassword = false;
  bool _awaitingConfirmation = false;

  void _changeMode() {
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _signingUp = !_signingUp;
      _password.clear();
      _showPassword = false;
      _message = null;
      _awaitingConfirmation = false;
    });
  }

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _contact.dispose();
    _address.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = widget.client?.auth;
    if (_busy || auth == null) return;
    _awaitingConfirmation = false;
    final email = _email.text.trim();
    final password = _password.text;
    final username = _username.text.trim();
    final contact = _contact.text.trim();
    final address = _address.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        password.isEmpty) {
      setState(() => _message = 'Enter your email address and password.');
      return;
    }
    if (_signingUp && (username.length < 2 || password.length < 8)) {
      setState(
        () => _message =
            'Use at least 2 characters for your username and 8 for your password.',
      );
      return;
    }
    if (_signingUp &&
        contact.isNotEmpty &&
        (!RegExp(r'^\+?[\d ()-]+$').hasMatch(contact) ||
            contact.replaceAll(RegExp(r'\D'), '').length < 7 ||
            contact.replaceAll(RegExp(r'\D'), '').length > 15)) {
      setState(
        () => _message = 'Enter a valid contact number or leave it blank.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (_signingUp) {
        final response = await auth.signUp(
          email: email,
          password: password,
          data: {
            'username': username,
            if (contact.isNotEmpty) 'contact_phone': contact,
            if (address.isNotEmpty) 'address': address,
          },
        );
        if (mounted && response.session == null) {
          _changeMode();
          setState(() {
            _awaitingConfirmation = true;
            _message =
                'Check your email for a confirmation link. Then come back and sign in.';
          });
        }
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
    } on AuthException catch (error) {
      if (mounted) {
        setState(
          () => _message = switch (error.code) {
            'email_not_confirmed' => 'Confirm your email before signing in.',
            'signup_disabled' => 'New registrations are currently closed.',
            'email_address_not_authorized' =>
              'This email address can’t receive a confirmation from this project.',
            'over_email_send_rate_limit' || 'over_request_rate_limit' =>
              'Too many attempts. Wait a little and try again.',
            'user_already_exists' => 'Try signing in with this email address.',
            'weak_password' => 'Choose a stronger password.',
            _ =>
              _signingUp
                  ? 'Could not create the account. Check your details and try again.'
                  : 'Could not sign in. Check your email and password.',
          },
        );
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _message = 'Could not reach the account service. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 760;
          final hero = _AccountHero(signingUp: _signingUp, wide: wide);
          final form = widget.client == null
              ? const Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Account service unavailable. Check the Supabase settings and reopen FixFirst.',
                    ),
                  ),
                )
              : AutofillGroup(child: _form(context));
          return SingleChildScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(16, wide ? 32 : 12, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 960 : 460),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: hero),
                          const SizedBox(width: 24),
                          Expanded(child: form),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 16,
                        children: [hero, form],
                      ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (_signingUp)
              Text('Account details', style: theme.textTheme.titleMedium),
            if (_signingUp)
              TextField(
                controller: _username,
                enabled: !_busy,
                maxLength: 40,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  helperText: 'Shown on your profile',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
            TextField(
              controller: _email,
              enabled: !_busy,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Email address',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            TextField(
              controller: _password,
              enabled: !_busy,
              obscureText: !_showPassword,
              autofillHints: [
                _signingUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              textInputAction: _signingUp
                  ? TextInputAction.next
                  : TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: _signingUp ? 'At least 8 characters' : null,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: _busy
                      ? null
                      : () => setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              onSubmitted: _signingUp ? null : (_) => _submit(),
            ),
            if (_signingUp) ...[
              const Divider(),
              Text('Optional details', style: theme.textTheme.titleMedium),
              TextField(
                controller: _contact,
                enabled: !_busy,
                maxLength: 25,
                autofillHints: const [AutofillHints.telephoneNumber],
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Contact number (optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              TextField(
                controller: _address,
                enabled: !_busy,
                maxLength: 160,
                maxLines: 2,
                autofillHints: const [AutofillHints.streetAddressLevel2],
                decoration: const InputDecoration(
                  labelText: 'Address or neighbourhood (optional)',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
            ],
            if (_message case final message?)
              Semantics(
                liveRegion: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _awaitingConfirmation
                        ? colors.secondaryContainer
                        : colors.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Icon(
                          _awaitingConfirmation
                              ? Icons.mark_email_unread_outlined
                              : Icons.info_outline,
                          color: _awaitingConfirmation
                              ? colors.onSecondaryContainer
                              : colors.onErrorContainer,
                        ),
                        Expanded(
                          child: Text(
                            message,
                            style: TextStyle(
                              color: _awaitingConfirmation
                                  ? colors.onSecondaryContainer
                                  : colors.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              iconAlignment: IconAlignment.end,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_forward_rounded, size: 19),
              label: Text(
                _signingUp
                    ? (_busy ? 'Creating account…' : 'Create account')
                    : (_busy ? 'Signing in…' : 'Sign in'),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _signingUp ? 'Already have an account?' : 'New to FixFirst?',
                ),
                TextButton(
                  onPressed: _busy ? null : _changeMode,
                  child: Text(_signingUp ? 'Back to sign in' : 'Sign up'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountHero extends StatelessWidget {
  const _AccountHero({required this.signingUp, required this.wide});
  final bool signingUp;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = signingUp
        ? const Color(0xffabe3ff)
        : const Color(0xffa6edd4);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: accent.withValues(alpha: .23)),
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: signingUp
                ? const [Color(0xff111f2b), Color(0xff1a3446)]
                : const [Color(0xff102321), Color(0xff194239)],
          ),
        ),
        child: CustomPaint(
          painter: _AccountCircuit(accent),
          child: Padding(
            padding: EdgeInsets.all(wide ? 28 : 18),
            child: LayoutBuilder(
              builder: (context, box) {
                final artSize = wide
                    ? 180.0
                    : (box.maxWidth * .33).clamp(68.0, 124.0).toDouble();
                final art = SizedBox.square(
                  dimension: artSize,
                  child: FittedBox(
                    child: _AccountIllustration(
                      signingUp: signingUp,
                      accent: accent,
                    ),
                  ),
                );
                final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 7,
                      children: [
                        Icon(Icons.phonelink_setup, size: 19, color: accent),
                        Flexible(
                          child: Text(
                            'FixFirst',
                            style: text.titleMedium?.copyWith(color: accent),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      signingUp ? 'Create an account' : 'Sign in to FixFirst',
                      style: (wide ? text.headlineMedium : text.headlineSmall)
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            height: 1.12,
                          ),
                    ),
                    if (!signingUp) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Compare repairs and replacements for your phone.',
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xffc9ded9),
                        ),
                      ),
                    ],
                  ],
                );
                if (wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 24,
                    children: [
                      Align(alignment: Alignment.centerRight, child: art),
                      heading,
                    ],
                  );
                }
                return Row(
                  spacing: 12,
                  children: [
                    Expanded(child: heading),
                    art,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountIllustration extends StatelessWidget {
  const _AccountIllustration({required this.signingUp, required this.accent});
  final bool signingUp;
  final Color accent;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: 124,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final size in [104.0, 82.0])
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent.withValues(alpha: .24)),
              ),
            ),
          Transform.rotate(
            angle: signingUp ? -.15 : .15,
            child: Container(
              width: 54,
              height: 88,
              decoration: BoxDecoration(
                color: signingUp
                    ? const Color(0xff193748)
                    : const Color(0xff16352e),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: accent.withValues(alpha: .8),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x60000000),
                    blurRadius: 15,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  Container(
                    width: 12,
                    height: 3,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Icon(
                    signingUp
                        ? Icons.person_outline_rounded
                          : Icons.lock_open_rounded,
                    color: accent,
                    size: 33,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 17,
            child: CircleAvatar(
              radius: 15,
              backgroundColor: accent,
              foregroundColor: const Color(0xff102321),
              child: Icon(
                signingUp ? Icons.add_rounded : Icons.check_rounded,
                size: 19,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AccountCircuit extends CustomPainter {
  const _AccountCircuit(this.accent);
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = accent.withValues(alpha: .13);
    final xStart = size.width * .55;
    for (double x = xStart; x < size.width; x += 12) {
      for (double y = 10; y < size.height; y += 12) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final trace = Path()
      ..moveTo(size.width, size.height * .21)
      ..lineTo(size.width * .85, size.height * .21)
      ..lineTo(size.width * .74, size.height * .39)
      ..lineTo(xStart, size.height * .39);
    canvas.drawPath(trace, paint);
    canvas.drawCircle(Offset(xStart, size.height * .39), 3, paint);
  }

  @override
  bool shouldRepaint(covariant _AccountCircuit oldDelegate) =>
      accent != oldDelegate.accent;
}

class _SavedPhonePanel extends StatefulWidget {
  const _SavedPhonePanel({
    super.key,
    required this.client,
    required this.endpoint,
    required this.email,
    required this.username,
    required this.selectedPhone,
    required this.onOpenPhone,
  });

  final SupabaseClient client;
  final Uri? endpoint;
  final String? email;
  final String? username;
  final AccountPhone? selectedPhone;
  final ValueChanged<AccountPhone> onOpenPhone;

  @override
  State<_SavedPhonePanel> createState() => _SavedPhonePanelState();
}

class _SavedPhonePanelState extends State<_SavedPhonePanel> {
  AccountPhone? _saved;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _syncPhone();
  }

  Future<void> _syncPhone([AccountPhone? phone]) async {
    final endpoint = widget.endpoint;
    if (endpoint == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final httpClient = http.Client();
    try {
      final auth = widget.client.auth;
      var session = auth.currentSession;
      if (session?.isExpired == true) {
        session = (await auth.refreshSession()).session;
      }
      if (!mounted || session == null) return;
      final request = http.Request(phone == null ? 'GET' : 'PUT', endpoint)
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer ${session.accessToken}';
      if (phone != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode({
          'variant_id': phone.variantId,
          'issue_id': phone.issueId,
        });
      }
      final response = await httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200)
        throw http.ClientException('Profile request failed');
      final saved = switch (jsonDecode(utf8.decode(response.bodyBytes))) {
        null => null,
        {
          'variant_id': final String variantId,
          'issue_id': final String? issueId,
          'name': final String name,
        } =>
          (variantId: variantId, issueId: issueId, name: name),
        _ => throw const FormatException('Invalid saved phone response'),
      };
      if (mounted) {
        setState(() {
          _saved = saved;
          _message = phone == null ? null : 'Phone saved.';
        });
      }
    } on Exception {
      if (mounted)
        setState(
          () => _message = 'Could not sync your saved phone. Try again.',
        );
    } finally {
      httpClient.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await widget.client.auth.signOut();
    } on Exception {
      if (mounted) setState(() => _message = 'Could not sign out. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.selectedPhone;
    final saved = _saved;
    final canSync = widget.endpoint != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.email case final email?)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: const Icon(Icons.person_rounded),
            ),
            title: Text(widget.username ?? 'Signed in'),
            subtitle: Text(email),
          ),
        if (_busy) const LinearProgressIndicator(),
        if (saved != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.smartphone_outlined),
            title: Text(saved.name),
            subtitle: const Text('Saved phone'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : () => widget.onOpenPhone(saved),
          )
        else if (canSync && !_busy && _message == null)
          const Text('No phone saved yet. Pick a phone in Compare.'),
        if (_message case final message?)
          Semantics(liveRegion: true, child: Text(message)),
        if (canSync && phone != null)
          FilledButton.icon(
            onPressed: _busy ? null : () => _syncPhone(phone),
            icon: const Icon(Icons.bookmark_outline),
            label: const Text('Save selected phone'),
          ),
        Wrap(
          spacing: 8,
          children: [
            if (canSync)
              TextButton(
                onPressed: _busy ? null : () => _syncPhone(),
                child: const Text('Refresh'),
              ),
            TextButton.icon(
              onPressed: _busy ? null : _signOut,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ],
    );
  }
}
