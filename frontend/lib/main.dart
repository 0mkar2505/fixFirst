import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account.dart';
import 'nearby.dart';

part 'discovery.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SupabaseClient? client;
  try {
    client = await configureAccounts();
  } on Exception {
    debugPrint('FixFirst could not initialize accounts.');
  }
  runApp(FixFirstApp(accounts: client));
}

const pine = Color(0xff81dfbf);
const paper = Color(0xff0e1515);
const _surface = Color(0xff182323);
const _ink = Color(0xffe9f4ef);
const _muted = Color(0xffa5b8b3);
const _line = Color(0xff344744);
const _onPine = Color(0xff07382c);
const _tintedSurface = Color(0xff233f36);
const names = {
  'repair': 'Repair',
  'refurbished': 'Refurbished',
  'new': 'Brand new',
};
const icons = {
  'repair': Icons.build_outlined,
  'refurbished': Icons.published_with_changes,
  'new': Icons.smartphone_outlined,
};
typedef Json = Map<String, dynamic>;

String rupees(int amount) {
  return formatPaise(amount * 100);
}

String get apiBase {
  const override = String.fromEnvironment('API_BASE_URL');
  final localBase = defaultTargetPlatform == TargetPlatform.android && !kIsWeb
      ? 'http://10.0.2.2:8000'
      : 'http://127.0.0.1:8000';
  return override.isNotEmpty
      ? override
      : (kIsWeb && !kDebugMode ? Uri.base.origin : localBase);
}

Future<dynamic> readApi(String path) async {
  final response = await http
      .get(Uri.parse('$apiBase/api/v1/$path'))
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) throw StateError('Request failed');
  return jsonDecode(utf8.decode(response.bodyBytes));
}

class FixFirstApp extends StatelessWidget {
  const FixFirstApp({super.key, this.accounts});
  final SupabaseClient? accounts;

  @override
  Widget build(BuildContext context) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: pine,
          brightness: Brightness.dark,
        ).copyWith(
          primary: pine,
          onPrimary: _onPine,
          surface: _surface,
          onSurface: _ink,
          onSurfaceVariant: _muted,
          outlineVariant: _line,
        );
    final theme = ThemeData(colorScheme: scheme);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _line),
    );
    return MaterialApp(
      title: 'FixFirst',
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(
        scaffoldBackgroundColor: paper,
        dividerColor: _line,
        textTheme: theme.textTheme.copyWith(
          headlineSmall: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -.6,
          ),
          titleLarge: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -.3,
          ),
          titleMedium: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        appBarTheme: const AppBarThemeData(
          backgroundColor: paper,
          foregroundColor: _ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: _surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _line),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: _surface,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: paper,
          border: fieldBorder,
          enabledBorder: fieldBorder,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        navigationBarTheme: NavigationBarThemeData(
          height: 68,
          backgroundColor: _surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: _tintedSurface,
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? pine : _muted,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: states.contains(WidgetState.selected) ? pine : _muted,
            ),
          ),
        ),
      ),
      home: _LaunchIntro(accounts: accounts),
    );
  }
}

class _LaunchIntro extends StatefulWidget {
  const _LaunchIntro({required this.accounts});
  final SupabaseClient? accounts;

  @override
  State<_LaunchIntro> createState() => _LaunchIntroState();
}

class _LaunchIntroState extends State<_LaunchIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  late final Animation<double> _fade = _intro.drive(
    Tween(
      begin: 1.0,
      end: 0.0,
    ).chain(CurveTween(curve: const Interval(.72, 1, curve: Curves.easeInOut))),
  );
  bool _introScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else if (!_introScheduled && !_intro.isCompleted) {
      _introScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_intro.isCompleted) _intro.forward();
      });
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _intro,
    child: _AccountGate(client: widget.accounts),
    builder: (context, home) {
      final finished = _intro.isCompleted;
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: !finished,
            child: IgnorePointer(ignoring: !finished, child: home),
          ),
          if (!finished)
            FadeTransition(
              opacity: _fade,
              child: const RepaintBoundary(
                child: ColoredBox(
                  color: Color(0xff173f31),
                  child: Center(
                    child: Text(
                      'FixFirst',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -2,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _AccountGate extends StatelessWidget {
  const _AccountGate({required this.client});

  final SupabaseClient? client;

  @override
  Widget build(BuildContext context) {
    final accounts = client;
    if (accounts == null) return const AccountAccessPage();
    return StreamBuilder<AuthState>(
      stream: accounts.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = accounts.auth.currentSession?.user;
        return user == null
            ? AccountAccessPage(client: accounts)
            : _ComparePage(key: ValueKey(user.id), accounts: accounts);
      },
    );
  }
}

class _ComparePage extends StatefulWidget {
  const _ComparePage({super.key, required this.accounts});
  final SupabaseClient accounts;

  @override
  State<_ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<_ComparePage> {
  _Tab destination = _Tab.home;
  late Future<List<Json>> catalogue;
  Future<Json>? result;
  Json? selectedPhone;
  Json? selectedIssue;
  bool shortRepairLife = false;
  int? installedQuote;

  @override
  void initState() {
    super.initState();
    catalogue = loadCatalogue();
  }

  Future<List<Json>> loadCatalogue() async =>
      (await readApi('variants') as List).cast<Json>();

  AccountPhone? get _accountPhone {
    final phone = selectedPhone;
    if (phone == null) return null;
    return (
      variantId: phone['id'] as String,
      issueId: selectedIssue?['id'] as String?,
      name: phone['name'] as String,
    );
  }

  Future<void> _openSavedPhone(AccountPhone saved) async {
    List<Json> phones;
    try {
      phones = await catalogue;
      final phone = phones
          .where((entry) => entry['id'] == saved.variantId)
          .firstOrNull;
      if (phone == null ||
          (saved.issueId != null &&
              !(phone['issues'] as List).any(
                (issue) => issue['id'] == saved.issueId,
              ))) {
        final query = Uri(
          queryParameters: {'variant_id': saved.variantId},
        ).query;
        final savedEntry = (await readApi('variants?$query') as List)
            .cast<Json>();
        phones = [
          ...savedEntry,
          ...phones.where((entry) => entry['id'] != saved.variantId),
        ];
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load the phone catalogue.')),
        );
      }
      return;
    }
    if (!mounted) return;
    final phone = phones
        .where((entry) => entry['id'] == saved.variantId)
        .firstOrNull;
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This phone is no longer in the catalogue.'),
        ),
      );
      return;
    }
    final issue = (phone['issues'] as List)
        .cast<Json>()
        .where((entry) => entry['id'] == saved.issueId)
        .firstOrNull;
    if (issue == null && (phone['issues'] as List).isNotEmpty) {
      await _pickDevice(phones, initialPhone: phone);
      return;
    }
    setState(() {
      choosePhone(phone, issue: issue);
      destination = _Tab.compare;
    });
  }

  void choosePhone(Json phone, {required Json? issue}) {
    shortRepairLife = false;
    installedQuote = null;
    selectedPhone = phone;
    selectedIssue = issue;
    loadComparison();
  }

  Future<void> _pickDevice(
    List<Json> phones, {
    Json? initialPhone,
    String? brand,
    String? issueId,
    bool edit = false,
    _Tab target = _Tab.compare,
  }) async {
    final selection = await showModalBottomSheet<({Json phone, Json issue})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (_) => _DevicePicker(
        phones: phones,
        phone: edit ? selectedPhone : initialPhone,
        brand: brand,
        issueId: edit ? (selectedIssue?['id'] as String?) : issueId,
      ),
    );
    if (!mounted || selection == null) return;
    setState(() {
      if (selection.phone != selectedPhone ||
          selection.issue != selectedIssue) {
        choosePhone(selection.phone, issue: selection.issue);
      }
      destination = target;
    });
  }

  void _navigate(_Tab tab) => setState(() => destination = tab);

  void loadComparison() {
    final issue = selectedIssue;
    final query = Uri(
      queryParameters: {
        'short_repair_life': '$shortRepairLife',
        if (installedQuote != null) 'installed_quote_rupees': '$installedQuote',
      },
    ).query;
    result = issue == null
        ? null
        : readApi(
            'variants/${selectedPhone!['id']}/issues/${issue['id']}/comparison?$query',
          ).then((value) => value as Json);
  }

  Future<void> editQuote() async {
    final form = GlobalKey<FormState>();
    var input = installedQuote?.toString() ?? '';
    final quote = await showDialog<int>(
      context: context,
      builder: (context) {
        void apply() {
          if (form.currentState!.validate()) {
            Navigator.pop(context, int.parse(input.trim(), radix: 10));
          }
        }

        return AlertDialog(
          title: const Text('Installed repair quote'),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: input,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Total in rupees',
                helperText: 'Include the part, labour and taxes.',
                prefixText: '₹ ',
              ),
              onChanged: (value) => input = value,
              onFieldSubmitted: (_) => apply(),
              validator: (value) {
                final amount = int.tryParse(value?.trim() ?? '', radix: 10);
                if (amount == null || amount < 1 || amount > 1000000) {
                  return 'Enter ₹1 to ₹10,00,000 in whole rupees.';
                }
                return null;
              },
            ),
          ),
          actions: [
            if (installedQuote != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 0),
                child: const Text('Remove quote'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: apply, child: const Text('Use total')),
          ],
        );
      },
    );
    if (!mounted || quote == null) return;
    setState(() {
      installedQuote = quote == 0 ? null : quote;
      loadComparison();
    });
  }

  Widget _buildShops() {
    final phone = selectedPhone;
    final issue = selectedIssue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PhotoHeader('mumbai-repair-shop.jpg', 'Shops in Mumbai'),
        const SizedBox(height: 14),
        FutureBuilder<List<Json>>(
          future: catalogue,
          builder: (context, snapshot) {
            final phones = snapshot.data;
            if (phones == null || phones.isEmpty)
              return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: _IssuePhoto(issue?['id']),
                  title: Text(phone?['name'] ?? 'Choose phone (optional)'),
                  subtitle: Text(
                    issue?['label'] ?? 'Match quotes to your phone',
                  ),
                  trailing: const Icon(Icons.expand_more),
                  onTap: () =>
                      _pickDevice(phones, edit: true, target: _Tab.shops),
                ),
              ),
            );
          },
        ),
        MumbaiShopFinder(
          phone: phone?['name'],
          issue: issue?['label'],
          privacyUri: Uri.parse('$apiBase/shop-search.html'),
          liveSearchAvailable: () async =>
              (await readApi('nearby/status'))['live_search'] == true,
          loadShops: (area, kind, coordinates) async {
            final query = Uri(
              queryParameters: {
                'area': area,
                'kind': kind,
                if (phone != null) 'variant_id': phone['id'] as String,
                if (issue != null) 'issue_id': issue['id'] as String,
                if (coordinates != null) ...{
                  'latitude': coordinates.lat.toStringAsFixed(3),
                  'longitude': coordinates.lng.toStringAsFixed(3),
                },
              },
            ).query;
            return await readApi('nearby/shops?$query') as Json;
          },
        ),
      ],
    );
  }

  Widget failure(VoidCallback retry) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Could not load FixFirst data. Check that the API is running.',
      ),
      TextButton.icon(
        onPressed: retry,
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    drawer: NavigationDrawer(
      selectedIndex: destination.index,
      onDestinationSelected: (index) {
        Navigator.pop(context);
        _navigate(_Tab.values[index]);
      },
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(26, 18, 16, 24),
          child: _Wordmark(),
        ),
        for (final tab in _Tab.values)
          NavigationDrawerDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.selectedIcon),
            label: Text(tab.label),
          ),
      ],
    ),
    appBar: AppBar(
      toolbarHeight: 66,
      title: const _Wordmark(),
      titleSpacing: 0,
      actions: [
        IconButton.filledTonal(
          tooltip: 'My profile',
          onPressed: () => _navigate(_Tab.profile),
          icon: const Icon(Icons.person_outline_rounded),
        ),
        const SizedBox(width: 14),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: destination.index,
      onDestinationSelected: (index) => _navigate(_Tab.values[index]),
      destinations: [
        for (final tab in _Tab.values)
          NavigationDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.selectedIcon),
            label: tab.label,
          ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        key: PageStorageKey(destination),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (destination == _Tab.profile) ...[
                    const _PhotoHeader('repair-workbench.jpg', 'My profile'),
                    const SizedBox(height: 14),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: AccountPanel(
                          client: widget.accounts,
                          apiBase: apiBase,
                          selectedPhone: _accountPhone,
                          onOpenPhone: _openSavedPhone,
                        ),
                      ),
                    ),
                    if (selectedPhone case final phone?) ...[
                      const SizedBox(height: 14),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          leading: _IssuePhoto(selectedIssue?['id']),
                          title: Text(phone['name']),
                          subtitle: const Text('Resume comparison'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _navigate(_Tab.compare),
                        ),
                      ),
                    ],
                  ] else if (destination == _Tab.shops)
                    _buildShops()
                  else
                    FutureBuilder<List<Json>>(
                      future: catalogue,
                      builder: (context, snapshot) {
                        if (snapshot.hasError)
                          return failure(
                            () => setState(() {
                              catalogue = loadCatalogue();
                            }),
                          );
                        if (!snapshot.hasData)
                          return const LinearProgressIndicator();
                        final phones = snapshot.requireData;
                        if (phones.isEmpty)
                          return const Text('No supported phones yet.');
                        final phone = selectedPhone;
                        if (destination == _Tab.home) {
                          return _Home(
                            phones: phones,
                            currentPhone: phone,
                            onCompare: () => _navigate(_Tab.compare),
                            onShops: () => _navigate(_Tab.shops),
                            onPick: ({brand, issueId}) => _pickDevice(
                              phones,
                              brand: brand,
                              issueId: issueId,
                            ),
                          );
                        }
                        if (phone == null) {
                          return _StartSelection(
                            onPick: () => _pickDevice(phones),
                          );
                        }
                        final deviceButton = Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            leading: _IssuePhoto(selectedIssue?['id']),
                            title: Text(phone['name']),
                            subtitle: Text(
                              selectedIssue?['label'] as String? ??
                                  'Choose an issue',
                            ),
                            trailing: const Icon(Icons.expand_more),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            onTap: () => _pickDevice(
                              phones,
                              edit: true,
                              target: destination,
                            ),
                          ),
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            deviceButton,
                            const SizedBox(height: 18),
                            if (result == null)
                              const Text('No supported issues for this phone.')
                            else
                              FutureBuilder<Json>(
                                future: result,
                                builder: (context, comparison) {
                                  if (comparison.connectionState !=
                                      ConnectionState.done)
                                    return const LinearProgressIndicator();
                                  if (comparison.hasError)
                                    return failure(
                                      () => setState(loadComparison),
                                    );
                                  return ComparisonView(
                                    data: comparison.requireData,
                                    phone: phone['name'],
                                    issue: selectedIssue!['label'],
                                    shortRepairLife: shortRepairLife,
                                    onEditQuote: editQuote,
                                    onLifeChanged: (value) => setState(() {
                                      shortRepairLife = value;
                                      loadComparison();
                                    }),
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<T?> _showPanel<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder content,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .76,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              content(context),
            ],
          ),
        ),
      ),
    ),
  ),
);

class _CompareIcon extends StatelessWidget {
  const _CompareIcon(this.icon, {this.branded = false});

  final IconData? icon;
  final bool branded;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: branded ? pine : _tintedSurface,
      borderRadius: BorderRadius.circular(12),
    ),
    alignment: Alignment.center,
    child: Icon(icon, size: 20, color: branded ? _onPine : pine),
  );
}

class ComparisonView extends StatelessWidget {
  const ComparisonView({
    super.key,
    required this.data,
    required this.phone,
    required this.issue,
    required this.shortRepairLife,
    required this.onEditQuote,
    required this.onLifeChanged,
  });
  final Json data;
  final String phone;
  final String issue;
  final bool shortRepairLife;
  final VoidCallback onEditQuote;
  final ValueChanged<bool> onLifeChanged;

  @override
  Widget build(BuildContext context) {
    final published = (data['published_prices'] as List? ?? []).cast<Json>();
    final parts = (data['published_parts'] as List? ?? []).cast<Json>();
    final enteredQuote = data['entered_repair_quote'] as Json?;
    final byKind = {
      for (final price in published) price['kind']: price,
      if (enteredQuote != null) 'repair': enteredQuote,
    };
    final quoteButton = FilledButton.tonalIcon(
      onPressed: onEditQuote,
      icon: const Icon(Icons.edit_outlined),
      label: Text(
        enteredQuote == null ? 'Use a repair quote' : 'Edit repair quote',
      ),
    );
    final leadingKinds = (data['lowest_projected_cost'] as List? ?? [])
        .cast<String>();
    final leading = leadingKinds.length == 1
        ? byKind[leadingKinds.single]
        : null;
    final missing = names.entries
        .where((entry) => !byKind.containsKey(entry.key))
        .map((entry) => entry.value)
        .join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DecisionSummary(
          leading: leading,
          tied: leadingKinds.length > 1,
          cheapest: names[data['lowest_listed_upfront']],
          usesQuote: enteredQuote != null,
        ),
        const SizedBox(height: 18),
        Text('Upfront prices', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (byKind.isNotEmpty)
          LayoutBuilder(
            builder: (context, box) {
              final stacked =
                  byKind.length == 1 ||
                  box.maxWidth < 305 ||
                  MediaQuery.textScalerOf(context).scale(14) > 16.8;
              final tiles = [
                for (final kind in names.keys.where(byKind.containsKey))
                  _PriceOption(
                    kind: kind,
                    price: byKind[kind],
                    component: kind == 'repair'
                        ? data['component'] as String?
                        : null,
                    stacked: stacked,
                  ),
              ];
              if (stacked) {
                return Column(spacing: 8, children: tiles);
              }
              return IntrinsicHeight(
                child: Row(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final tile in tiles) Expanded(child: tile)],
                ),
              );
            },
          ),
        if (missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Prices not on file · $missing',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: _muted),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            quoteButton,
            if (data['can_adjust_repair_life'] == true)
              OutlinedButton.icon(
                onPressed: () => _adjustRepairLife(context),
                icon: const Icon(Icons.tune),
                label: Text(
                  shortRepairLife ? '1-year repair' : 'Repair lifespan',
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const _CompareIcon(Icons.fact_check_outlined),
            title: const Text('Parts & sources'),
            subtitle: parts.isEmpty
                ? null
                : Text(
                    "Part only · ${formatPaise(parts.first['price_paise'])} before installation",
                  ),
            trailing: const Icon(Icons.chevron_right),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            onTap: () => _showPanel<void>(
              context,
              title: 'Parts & sources',
              content: (context) => _buildEvidence(context, parts),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _adjustRepairLife(BuildContext context) async {
    var oneYear = shortRepairLife;
    final value = await _showPanel<bool>(
      context,
      title: 'Repair lifespan',
      content: (context) => StatefulBuilder(
        builder: (context, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'See how a shorter repair lifespan changes the estimated cost per year.',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Assume one more year after repair'),
              value: oneYear,
              onChanged: (value) => setState(() => oneYear = value),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, oneYear),
              child: const Text('Apply estimate'),
            ),
          ],
        ),
      ),
    );
    if (context.mounted && value != null && value != shortRepairLife) {
      onLifeChanged(value);
    }
  }

  Widget _buildEvidence(BuildContext context, List<Json> parts) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpansionTile(
          key: PageStorageKey('$phone:$issue:environmental-impact'),
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.eco_outlined),
          title: const Text('Environmental impact'),
          subtitle: const Text(
            'Insufficient comparable evidence to rank options',
          ),
          children: [
            Align(alignment: Alignment.centerLeft, child: Text(data['impact'])),
            if (data['environmental_source'] case final String source)
              Align(
                alignment: Alignment.centerLeft,
                child: SourceLink(
                  uri: Uri.parse(source),
                  label: 'View lifecycle report',
                  icon: Icons.open_in_new,
                ),
              ),
          ],
        ),
        if (parts.isNotEmpty)
          ExpansionTile(
            key: PageStorageKey('$phone:$issue:parts'),
            tilePadding: EdgeInsets.zero,
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Parts only'),
            subtitle: const Text('Component prices without installation'),
            children: [
              for (final part in parts)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${formatPaise(part['price_paise'])} · ${part['provider']}",
                          style: text.titleMedium,
                        ),
                        Text(part['details']),
                        Text(
                          "Checked ${part['checked_on']}",
                          style: text.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        SourceLink(
                          uri: Uri.parse(part['source_url']),
                          label: 'View part listing',
                          icon: Icons.open_in_new,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        if ((data['options'] as List).any(
          (option) => option['price_paise'] != null,
        ))
          ExpansionTile(
            key: PageStorageKey('$phone:$issue:example'),
            title: const Text('View the illustrative comparison'),
            tilePadding: EdgeInsets.zero,
            leading: const Icon(Icons.calculate_outlined),
            children: [_buildExample(context)],
          ),
      ],
    );
  }

  Widget _buildExample(BuildContext context) {
    final options = (data['options'] as List).cast<Json>();
    final heading = Theme.of(
      context,
    ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold);
    final pick = names[data['recommended']];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$phone · $issue', style: heading),
        const SizedBox(height: 4),
        if (data['illustrative'] == true)
          const Text(
            'Illustrative prices and lifespans. No live quotes or stock confirmations.',
          ),
        const SizedBox(height: 16),
        Table(
          columnWidths: const {
            0: FlexColumnWidth(1.2),
            1: FlexColumnWidth(1.1),
            2: FlexColumnWidth(.8),
            3: FlexColumnWidth(1.1),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            _row(['Option', 'Upfront', 'Life', 'Per year'], header: true),
            for (final option in options)
              _row([
                names[option['kind']]!,
                option['price_paise'] == null
                    ? option['status']
                    : rupees((option['price_paise'] as int) ~/ 100),
                option['years'] == null ? '—' : "${option['years']} yr",
                option['annual_rupees'] == null
                    ? '—'
                    : rupees(option['annual_rupees']),
              ]),
          ],
        ),
        const SizedBox(height: 20),
        DecoratedBox(
          decoration: BoxDecoration(
            color: _tintedSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pick == null
                      ? 'No single recommendation'
                      : 'Recommended · $pick',
                  style: heading,
                ),
                const SizedBox(height: 8),
                Text("${data['reason']} ${data['assumption']}"),
                const SizedBox(height: 8),
                Text(
                  "Lowest upfront cost · ${names[data['lowest_upfront']] ?? 'Awaiting a complete quote'}",
                ),
                Text("Environmental impact · ${data['impact']}"),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('What each price covers', style: heading),
        for (final option in options)
          ExpansionTile(
            key: PageStorageKey("$phone:$issue:example:${option['kind']}"),
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(icons[option['kind']], color: pine),
            title: Text(names[option['kind']]!),
            expandedAlignment: Alignment.centerLeft,
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "${option['coverage']} Warranty unknown.\nSource: ${option['source']} · Example dated ${option['sample_date']}.",
                ),
              ),
            ],
          ),
      ],
    );
  }

  TableRow _row(List<String> labels, {bool header = false}) => TableRow(
    decoration: BoxDecoration(
      color: header ? _tintedSurface : _surface,
      border: const Border(bottom: BorderSide(color: _line)),
    ),
    children: [
      for (final label in labels)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: _ink,
              fontWeight: header ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
    ],
  );
}

class _DecisionSummary extends StatelessWidget {
  const _DecisionSummary({
    required this.leading,
    required this.tied,
    required this.cheapest,
    required this.usesQuote,
  });

  final Json? leading;
  final bool tied;
  final String? cheapest;
  final bool usesQuote;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final winner = leading;
    const muted = Color(0xffd9ebdf);
    final showIllustration = MediaQuery.textScalerOf(context).scale(14) <= 16.8;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff153a2e), Color(0xff245942)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lowest estimated annual cost',
                        style: text.labelLarge?.copyWith(color: muted),
                      ),
                      const SizedBox(height: 5),
                      if (winner != null) ...[
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              rupees(winner['annual_rupees']),
                              style: text.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '/ year',
                              style: text.bodySmall?.copyWith(color: muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${names[winner['kind']]} · ${winner['assumed_years']} yr"
                          "${winner['kind'] == 'repair' && usesQuote ? ' · Your quote' : ''}",
                          style: text.bodyMedium?.copyWith(color: muted),
                        ),
                      ] else
                        Text(
                          tied ? 'Multiple options tie' : 'More prices needed',
                          style: text.titleMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
                if (winner != null && showIllustration) ...[
                  const SizedBox(width: 12),
                  ExcludeSemantics(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: const Color(0xff346851),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xff588471)),
                      ),
                      child: Icon(
                        icons[winner['kind']],
                        color: const Color(0xffd2efcd),
                        size: 34,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (cheapest != null) ...[
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xff507466)),
              const SizedBox(height: 8),
              Text(
                'Lowest upfront among priced options · $cheapest',
                style: text.bodySmall?.copyWith(color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _optionColors = {
  'repair': (Color(0xff244638), Color(0xff99e2b8)),
  'refurbished': (Color(0xff273950), Color(0xffabcaff)),
  'new': (Color(0xff453623), Color(0xffffd39c)),
};

class _PriceOption extends StatelessWidget {
  const _PriceOption({
    required this.kind,
    required this.price,
    required this.component,
    required this.stacked,
  });

  final String kind;
  final Json? price;
  final String? component;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final offer = price;
    final annual = offer?['annual_rupees'] as int?;
    final unavailable = offer?['status'] == 'Out of stock';
    final replacement = offer?['status'] == 'New replacement';
    final label = replacement ? 'New model' : names[kind]!;
    final amount = offer == null ? '—' : formatPaise(offer['price_paise']);
    final status = unavailable
        ? 'Out of stock'
        : annual == null
        ? 'No annual estimate'
        : '${rupees(annual)}/yr';
    final (background, foreground) = _optionColors[kind]!;
    final badge = CircleAvatar(
      radius: 18,
      backgroundColor: background,
      foregroundColor: foreground,
      child: Icon(icons[kind], size: 20),
    );
    final open = () => _showPanel<void>(
      context,
      title: label,
      content: (context) => _buildDetails(context, offer),
    );
    const arrow = Icon(Icons.chevron_right, size: 17, color: _muted);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: stacked
          ? ListTile(
              leading: badge,
              title: Text(label),
              subtitle: Text(
                offer == null ? 'Price unavailable' : '$amount · $status',
              ),
              trailing: arrow,
              onTap: open,
            )
          : InkWell(
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [badge, arrow],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      style: text.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      amount,
                      style: text.titleMedium?.copyWith(
                        color: unavailable ? _muted : foreground,
                        letterSpacing: -.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      offer == null ? 'No price' : status,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildDetails(BuildContext context, Json? offer) {
    final text = Theme.of(context).textTheme;
    final annual = offer?['annual_rupees'] as int?;
    final years = offer?['assumed_years'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (offer == null)
          const Text('Published price unavailable.')
        else ...[
          Text('Upfront price', style: text.labelLarge),
          Text(formatPaise(offer['price_paise']), style: text.headlineSmall),
          if (annual != null)
            Text(
              '${rupees(annual)} per year · $years ${years == 1 ? 'year' : 'years'} of use',
            ),
          const Divider(height: 24),
          Text(
            "${offer['provider']} · ${offer['status']}",
            style: text.titleSmall,
          ),
          if (offer['checked_on'] case final String date)
            Text('Checked $date', style: text.bodySmall),
          const SizedBox(height: 8),
          Text(offer['details']),
          if ((offer['age_days'] as int? ?? 0) > 30)
            const Text('Recheck price and availability with the seller.'),
          if (offer['source_url'] case final String source)
            SourceLink(
              uri: Uri.parse(source),
              label: "View ${offer['provider']}",
              icon: Icons.open_in_new,
            ),
        ],
        if (component != null) ...[
          const SizedBox(height: 8),
          Text('Component to check · $component'),
        ],
      ],
    );
  }
}
