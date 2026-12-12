import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'nearby.dart';

void main() => runApp(const FixFirstApp());

const pine = Color(0xff145b45);
const paper = Color(0xfff5f8f4);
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
  Widget build(BuildContext context) => MaterialApp(
    title: 'FixFirst',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: pine),
      scaffoldBackgroundColor: paper,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        height: 72,
        backgroundColor: Color(0xffeaf3eb),
        indicatorColor: Color(0xffbfe6ce),
      ),
    ),
    home: const ComparePage(),
  );
}

class ComparePage extends StatefulWidget {
  const ComparePage({super.key});

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  int destination = 0;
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

  Future<List<Json>> loadCatalogue() async {
    final phones = (await readApi('variants') as List).cast<Json>();
    if (mounted && phones.isNotEmpty) choosePhone(phones.first);
    return phones;
  }

  void choosePhone(Json phone) {
    shortRepairLife = false;
    installedQuote = null;
    selectedPhone = phone;
    final issues = (phone['issues'] as List).cast<Json>();
    selectedIssue = issues.firstOrNull;
    loadComparison();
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
    appBar: AppBar(
      title: const Text(
        'FixFirst',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      leading: const Center(child: Icon(Icons.build_circle_outlined, size: 28)),
      backgroundColor: pine,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: destination,
      onDestinationSelected: (index) => setState(() => destination = index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.compare_arrows_outlined),
          selectedIcon: Icon(Icons.compare_arrows),
          label: 'Compare',
        ),
        NavigationDestination(
          icon: Icon(Icons.location_on_outlined),
          selectedIcon: Icon(Icons.location_on),
          label: 'Find shops',
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        key: PageStorageKey(destination),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (destination == 0) ...[
                    const _CompareHeader(),
                    const SizedBox(height: 20),
                  ],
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
                      final phone = selectedPhone!;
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
                            Card(
                              margin: const EdgeInsets.only(bottom: 16),
                              child: ListTile(
                                leading: const Icon(Icons.smartphone_outlined),
                                title: Text(phone['name']),
                                subtitle: Text(issue['label']),
                                trailing: TextButton(
                                  onPressed: () =>
                                      setState(() => destination = 0),
                                  child: const Text('Change'),
                                ),
                              ),
                            ),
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
                      final brand = phone['brand'] as String;
                      final brands =
                          phones
                              .map((phone) => phone['brand'] as String)
                              .toSet()
                              .toList()
                            ..sort();
                      final brandPhones = phones
                          .where((phone) => phone['brand'] == brand)
                          .toList();
                      final issues = (phone['issues'] as List).cast<Json>();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(
                            builder: (context, box) {
                              final brandField = DropdownMenu<String>(
                                expandedInsets: EdgeInsets.zero,
                                label: const Text('Brand'),
                                initialSelection: brand,
                                dropdownMenuEntries: [
                                  for (final name in brands)
                                    DropdownMenuEntry(value: name, label: name),
                                ],
                                onSelected: (value) {
                                  if (value != null && value != brand) {
                                    setState(
                                      () => choosePhone(
                                        phones.firstWhere(
                                          (phone) => phone['brand'] == value,
                                        ),
                                      ),
                                    );
                                  }
                                },
                              );
                              final phoneField = DropdownMenu<Json>(
                                key: ValueKey(brand),
                                expandedInsets: EdgeInsets.zero,
                                label: const Text('Phone and storage'),
                                initialSelection: phone,
                                enableFilter: true,
                                requestFocusOnTap: true,
                                dropdownMenuEntries: [
                                  for (final p in brandPhones)
                                    DropdownMenuEntry(
                                      value: p,
                                      label: p['name'],
                                    ),
                                ],
                                onSelected: (p) {
                                  if (p != null) setState(() => choosePhone(p));
                                },
                              );
                              final issueField = DropdownMenu<Json>(
                                key: ValueKey(phone['id']),
                                expandedInsets: EdgeInsets.zero,
                                label: const Text('Issue'),
                                initialSelection: selectedIssue,
                                dropdownMenuEntries: [
                                  for (final i in issues)
                                    DropdownMenuEntry(
                                      value: i,
                                      label: i['label'],
                                    ),
                                ],
                                onSelected: (i) {
                                  if (i != null)
                                    setState(() {
                                      selectedIssue = i;
                                      shortRepairLife = false;
                                      installedQuote = null;
                                      loadComparison();
                                    });
                                },
                              );
                              if (box.maxWidth < 600) {
                                return Column(
                                  children: [
                                    brandField,
                                    const SizedBox(height: 12),
                                    phoneField,
                                    const SizedBox(height: 12),
                                    issueField,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(flex: 2, child: brandField),
                                  const SizedBox(width: 16),
                                  Expanded(flex: 3, child: phoneField),
                                  const SizedBox(width: 16),
                                  Expanded(flex: 2, child: issueField),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),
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

class _CompareHeader extends StatelessWidget {
  const _CompareHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xffdfefe4),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Repair, refurbish or replace?',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: pine,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose your phone and what needs fixing.',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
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
    final example = _buildExample(context);
    final quoteButton = OutlinedButton.icon(
      onPressed: onEditQuote,
      icon: const Icon(Icons.edit_outlined),
      label: Text(
        enteredQuote == null ? 'Use a repair quote' : 'Edit repair quote',
      ),
    );
    if (byKind.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [quoteButton, const SizedBox(height: 12), example],
      );
    }

    final text = Theme.of(context).textTheme;
    final leadingKinds = (data['lowest_projected_cost'] as List? ?? [])
        .cast<String>();
    final leading = leadingKinds.length == 1
        ? byKind[leadingKinds.single]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$phone · $issue',
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          enteredQuote == null
              ? 'Published price snapshot'
              : 'Comparison with your repair quote',
        ),
        if (names[data['lowest_listed_upfront']] case final String cheapest)
          Text('Lowest upfront among priced options · $cheapest'),
        if (data['component'] case final String component)
          Text('Component to check · $component'),
        const SizedBox(height: 4),
        const Text(
          'Confirm the current total and availability for your PIN code. Annual costs use assumed lifespans.',
        ),
        if (leading != null)
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xffdeeee2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${names[leading['kind']]} has the lowest estimated annual cost',
                  style: text.titleMedium?.copyWith(
                    color: pine,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${rupees(leading['annual_rupees'])} per year using '
                  '${leading['kind'] == 'repair' && enteredQuote != null ? 'your quote' : 'the listed price'} and '
                  '${leading['assumed_years']} ${leading['assumed_years'] == 1 ? 'year' : 'years'} of use.',
                ),
              ],
            ),
          ),
        if (leadingKinds.length > 1)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Multiple options tie for the lowest estimated annual cost.',
            ),
          ),
        const SizedBox(height: 12),
        Align(alignment: Alignment.centerLeft, child: quoteButton),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth >= 740
                ? (box.maxWidth - 24) / 3
                : box.maxWidth;
            final details = Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final kind in names.keys)
                  SizedBox(
                    width: width,
                    child: byKind[kind] != null
                        ? _PublishedPriceCard(price: byKind[kind]!)
                        : Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              leading: Icon(icons[kind], color: pine),
                              title: Text(names[kind]!),
                              subtitle: const Text(
                                'Published price unavailable',
                              ),
                            ),
                          ),
                  ),
              ],
            );
            if (box.maxWidth >= 740) return details;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final kind in names.keys)
                          Expanded(
                            child: Column(
                              children: [
                                Text(names[kind]!, textAlign: TextAlign.center),
                                Text(
                                  byKind[kind] == null
                                      ? 'Unavailable'
                                      : byKind[kind]!['status'] ==
                                            'Out of stock'
                                      ? 'Out of stock'
                                      : formatPaise(
                                          byKind[kind]!['price_paise'],
                                        ),
                                  textAlign: TextAlign.center,
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                details,
              ],
            );
          },
        ),
        if (data['can_adjust_repair_life'] == true)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Assume only one more year after repair'),
            value: shortRepairLife,
            onChanged: onLifeChanged,
          ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Check the final installed repair quote before deciding.',
          ),
        ),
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
        if (parts.isNotEmpty) ...[
          Text('Parts only', style: text.titleLarge),
          const SizedBox(height: 6),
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
        if ((data['options'] as List).any(
          (option) => option['price_paise'] != null,
        ))
          ExpansionTile(
            key: PageStorageKey('$phone:$issue:example'),
            title: const Text('View the illustrative comparison'),
            tilePadding: EdgeInsets.zero,
            children: [example],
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
        if (data['can_adjust_repair_life'] == true &&
            (data['published_prices'] as List? ?? []).isEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Assume only one more year after repair'),
            value: shortRepairLife,
            onChanged: onLifeChanged,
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

class _PublishedPriceCard extends StatelessWidget {
  const _PublishedPriceCard({required this.price});
  final Json price;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final years = price['assumed_years'];
    final annual = price['annual_rupees'] as int?;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icons[price['kind']], color: pine),
            const SizedBox(height: 8),
            Text(names[price['kind']]!, style: text.titleMedium),
            Text(
              formatPaise(price['price_paise']),
              style: text.headlineSmall?.copyWith(
                color: pine,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text("${price['provider']} · ${price['status']}"),
            if (price['checked_on'] case final String date)
              Text('Checked $date', style: text.bodySmall),
            if ((price['age_days'] as int? ?? 0) > 30)
              const Text('Recheck price and availability'),
            if (annual != null)
              Text(
                '${rupees(annual)}/year over $years ${years == 1 ? 'year' : 'years'}',
              ),
            const SizedBox(height: 8),
            Text(price['details']),
            if (price['source_url'] case final String source) ...[
              const SizedBox(height: 12),
              SourceLink(
                uri: Uri.parse(source),
                label: "View ${price['provider']}",
                icon: Icons.open_in_new,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
