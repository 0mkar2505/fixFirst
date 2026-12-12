import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'nearby.dart';

void main() => runApp(const FixFirstApp());

const pine = Color(0xff225743);
const paper = Color(0xfff5f6f0);
const _ink = Color(0xff192a21);
const _line = Color(0xffdce4da);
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
  const FixFirstApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: pine).copyWith(
      primary: pine,
      surface: Colors.white,
      onSurface: _ink,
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
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _line),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: paper,
          border: fieldBorder,
          enabledBorder: fieldBorder,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          height: 66,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Color(0xffdcecdc),
        ),
      ),
      home: const ComparePage(),
    );
  }
}

class ComparePage extends StatefulWidget {
  const ComparePage({super.key});

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  int destination = 0;
  String profileName = '';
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

  void choosePhone(Json phone, {required Json? issue}) {
    shortRepairLife = false;
    installedQuote = null;
    selectedPhone = phone;
    selectedIssue = issue;
    loadComparison();
  }

  Future<void> _pickDevice(List<Json> phones) async {
    final selection = await _showPanel<({Json phone, Json? issue})>(
      context,
      title: 'Phone and issue',
      content: (_) => _DevicePicker(
        phones: phones,
        phone: selectedPhone,
        issue: selectedIssue,
      ),
    );
    if (!mounted || selection == null) return;
    if (selection.phone == selectedPhone && selection.issue == selectedIssue) {
      return;
    }
    setState(() => choosePhone(selection.phone, issue: selection.issue));
  }

  Future<void> _editProfile() async {
    var name = profileName;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Display name'),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name'),
          onChanged: (value) => name = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && value != null) setState(() => profileName = value);
  }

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
      selectedIndex: destination,
      onDestinationSelected: (index) {
        Navigator.pop(context);
        setState(() => destination = index);
      },
      children: const [
        Padding(
          padding: EdgeInsets.fromLTRB(28, 18, 16, 16),
          child: Text(
            'FixFirst',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.space_dashboard_outlined),
          label: Text('Compare'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.storefront_outlined),
          label: Text('Find shops'),
        ),
        NavigationDrawerDestination(
          icon: Icon(Icons.person_outline),
          label: Text('My profile'),
        ),
      ],
    ),
    appBar: AppBar(
      title: const Text(
        'FixFirst',
        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.7),
      ),
      titleSpacing: 0,
    ),
    bottomNavigationBar: destination == 2
        ? null
        : NavigationBar(
            selectedIndex: destination,
            onDestinationSelected: (index) =>
                setState(() => destination = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.space_dashboard_outlined),
                selectedIcon: Icon(Icons.space_dashboard),
                label: 'Compare',
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront),
                label: 'Find shops',
              ),
            ],
          ),
    body: SafeArea(
      child: ListView(
        key: PageStorageKey(destination),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (destination == 1) ...[
                    Text(
                      'Find shops in Mumbai',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (destination == 2) ...[
                    Text(
                      'My profile',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const _CompareIcon(
                              Icons.person_outline,
                              branded: true,
                            ),
                            title: Text(
                              profileName.isEmpty ? 'Guest' : profileName,
                            ),
                            subtitle: const Text('Demo profile'),
                            trailing: IconButton(
                              tooltip: 'Edit display name',
                              onPressed: _editProfile,
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const _CompareIcon(
                              Icons.smartphone_outlined,
                            ),
                            title: const Text('My phone'),
                            subtitle: Text(
                              selectedPhone?['name'] as String? ??
                                  'Choose your phone',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => setState(() => destination = 0),
                          ),
                        ],
                      ),
                    ),
                  ] else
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
                        if (phone == null) {
                          return Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const _CompareIcon(
                                    Icons.smartphone_outlined,
                                    branded: true,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Choose your phone',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Pick your model and what needs fixing.',
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: () => _pickDevice(phones),
                                    icon: const Icon(Icons.arrow_forward),
                                    label: const Text('Select phone'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final deviceButton = Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: const _CompareIcon(
                              Icons.smartphone_outlined,
                            ),
                            title: Text(phone['name']),
                            subtitle: Text(
                              selectedIssue?['label'] as String? ??
                                  'Choose an issue',
                            ),
                            trailing: const Icon(Icons.expand_more),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            onTap: () => _pickDevice(phones),
                          ),
                        );
                        if (destination == 1) {
                          final issue = selectedIssue;
                          if (issue == null) {
                            return const Text(
                              'Select a phone and issue on Compare to find shops.',
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              deviceButton,
                              const SizedBox(height: 12),
                              MumbaiShopFinder(
                                phone: phone['name'],
                                issue: issue['label'],
                                privacyUri: Uri.parse(
                                  '$apiBase/shop-search.html',
                                ),
                                loadShops: (area, kind, coordinates) async {
                                  final query = Uri(
                                    queryParameters: {
                                      'area': area,
                                      'kind': kind,
                                      'variant_id': phone['id'] as String,
                                      'issue_id': issue['id'] as String,
                                      if (coordinates != null) ...{
                                        'latitude': coordinates.lat
                                            .toStringAsFixed(3),
                                        'longitude': coordinates.lng
                                            .toStringAsFixed(3),
                                      },
                                    },
                                  ).query;
                                  return await readApi('nearby/shops?$query')
                                      as Json;
                                },
                              ),
                            ],
                          );
                        }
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

class _DevicePicker extends StatefulWidget {
  const _DevicePicker({
    required this.phones,
    required this.phone,
    required this.issue,
  });

  final List<Json> phones;
  final Json? phone;
  final Json? issue;

  @override
  State<_DevicePicker> createState() => _DevicePickerState();
}

class _DevicePickerState extends State<_DevicePicker> {
  late Json? _phone = widget.phone;
  late String? _brand = widget.phone?['brand'] as String?;
  late Json? _issue = widget.issue;

  void _choosePhone(Json phone) => setState(() {
    if (phone == _phone) return;
    _phone = phone;
    _issue = null;
  });

  @override
  Widget build(BuildContext context) {
    final brand = _brand;
    final selectedPhone = _phone;
    final brands =
        widget.phones.map((phone) => phone['brand'] as String).toSet().toList()
          ..sort();
    final issues = (selectedPhone?['issues'] as List? ?? []).cast<Json>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownMenu<String>(
          expandedInsets: EdgeInsets.zero,
          leadingIcon: const Icon(Icons.business_outlined),
          label: const Text('Brand'),
          initialSelection: brand,
          dropdownMenuEntries: [
            for (final value in brands)
              DropdownMenuEntry(value: value, label: value),
          ],
          onSelected: (value) {
            if (value != null && value != brand) {
              setState(() {
                _brand = value;
                _phone = null;
                _issue = null;
              });
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownMenu<Json>(
          key: ValueKey(brand),
          expandedInsets: EdgeInsets.zero,
          leadingIcon: const Icon(Icons.smartphone_outlined),
          label: const Text('Phone and storage'),
          initialSelection: _phone,
          enabled: brand != null,
          enableFilter: true,
          requestFocusOnTap: true,
          dropdownMenuEntries: [
            for (final phone in widget.phones)
              if (phone['brand'] == brand)
                DropdownMenuEntry(value: phone, label: phone['name']),
          ],
          onSelected: (phone) {
            if (phone != null) _choosePhone(phone);
          },
        ),
        const SizedBox(height: 18),
        Text(
          'What needs fixing?',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (selectedPhone == null)
          const Text('Select a phone to see its issues.')
        else if (issues.isEmpty)
          const Text('No supported issues for this phone.')
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final issue in issues)
                ChoiceChip(
                  label: Text(issue['label']),
                  selected: _issue == issue,
                  onSelected: (_) => setState(() => _issue = issue),
                ),
            ],
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed:
              selectedPhone == null || (issues.isNotEmpty && _issue == null)
              ? null
              : () => Navigator.pop(context, (
                  phone: selectedPhone,
                  issue: _issue,
                )),
          icon: const Icon(Icons.check),
          label: const Text('Apply selection'),
        ),
      ],
    );
  }
}

class _CompareIcon extends StatelessWidget {
  const _CompareIcon(this.icon, {this.branded = false});

  final IconData? icon;
  final bool branded;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: branded ? pine : const Color(0xffe9f1e8),
      borderRadius: BorderRadius.circular(12),
    ),
    alignment: Alignment.center,
    child: Icon(icon, size: 20, color: branded ? Colors.white : pine),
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
        LayoutBuilder(
          builder: (context, box) {
            final stacked =
                box.maxWidth < 305 ||
                MediaQuery.textScalerOf(context).scale(14) > 16.8;
            final tiles = [
              for (final kind in names.keys)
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
            title: const Text('Evidence & examples'),
            trailing: const Icon(Icons.chevron_right),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            onTap: () => _showPanel<void>(
              context,
              title: 'Evidence & examples',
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
        if ((data['published_prices'] as List? ?? []).isEmpty ||
            (data['options'] as List).any(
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
            color: const Color(0xffdeeee2),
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
      color: header ? pine : Colors.white,
      border: const Border(bottom: BorderSide(color: Color(0xffdbe3dc))),
    ),
    children: [
      for (final label in labels)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: header ? Colors.white : const Color(0xff193127),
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
  'repair': (Color(0xffe1efde), Color(0xff295b37)),
  'refurbished': (Color(0xffe1ebf9), Color(0xff2c4e80)),
  'new': (Color(0xfff7ebd7), Color(0xff76501f)),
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
    const arrow = Icon(Icons.chevron_right, size: 17, color: Color(0xff536457));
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
                        color: unavailable
                            ? const Color(0xff536457)
                            : foreground,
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
