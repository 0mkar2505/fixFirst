part of 'main.dart';

enum _Tab {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  compare(
    'Compare',
    Icons.compare_arrows_rounded,
    Icons.compare_arrows_rounded,
  ),
  shops('Shops', Icons.storefront_outlined, Icons.storefront),
  profile('Profile', Icons.person_outline, Icons.person);

  const _Tab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(11)),
          color: pine,
        ),
        child: Padding(
          padding: EdgeInsets.all(6),
          child: Icon(Icons.phonelink_setup, color: _onPine, size: 23),
        ),
      ),
      SizedBox(width: 9),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'FixFirst',
            style: TextStyle(
              color: _ink,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
        ),
      ),
    ],
  );
}

class _Photo extends StatelessWidget {
  const _Photo(this.file, {this.width, this.height});
  final String file;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final logicalWidth = width ?? constraints.maxWidth;
      return Image.asset(
        'assets/images/$file',
        width: width ?? double.infinity,
        height: height,
        fit: BoxFit.cover,
        cacheWidth: kIsWeb
            ? null
            : (logicalWidth * MediaQuery.devicePixelRatioOf(context))
                  .ceil()
                  .clamp(160, 1200)
                  .toInt(),
        excludeFromSemantics: true,
      );
    },
  );
}

const _repairs = {
  'display': ('Screen', 'glass-repair.png'),
  'battery': ('Battery', 'battery.png'),
  'charging': ('Charging', 'cable-phone.png'),
  'back-panel': ('Back panel', 'more-repair.png'),
};

class _IssuePhoto extends StatelessWidget {
  const _IssuePhoto(this.issue);
  final String? issue;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: _Photo(
      _repairs[issue]?.$2 ?? 'repair-mat.png',
      width: 50,
      height: 50,
    ),
  );
}

class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader(this.file, this.title);
  final String file;
  final String title;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Stack(
      children: [
        Positioned.fill(child: _Photo(file)),
        Container(
          alignment: Alignment.bottomLeft,
          constraints: const BoxConstraints(minHeight: 145),
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xe2062825)],
            ),
          ),
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({
    required this.phones,
    required this.currentPhone,
    required this.onPick,
    required this.onCompare,
    required this.onShops,
  });
  final List<Json> phones;
  final Json? currentPhone;
  final void Function({String? brand, String? issueId}) onPick;
  final VoidCallback onCompare;
  final VoidCallback onShops;

  @override
  Widget build(BuildContext context) {
    final brands = <String, int>{};
    final supported = <String>{};
    for (final phone in phones) {
      final brand = phone['brand'] as String;
      brands[brand] = (brands[brand] ?? 0) + 1;
      for (final issue in phone['issues'] as List) {
        supported.add(issue['id']);
      }
    }
    final featured = {
      'Apple',
      'Samsung',
      'Google',
      'OnePlus',
      ...brands.keys,
    }.where(brands.containsKey).take(4);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroBanner(onPick: onPick),
        if (currentPhone case final phone?) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const _CompareIcon(Icons.compare_arrows_rounded),
              title: Text(phone['name']),
              subtitle: const Text('Resume comparison'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onCompare,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text('Browse by brand', style: text.titleLarge)),
            TextButton(onPressed: onPick, child: const Text('See all')),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            final columns =
                box.maxWidth < 310 ||
                    MediaQuery.textScalerOf(context).scale(14) > 17
                ? 2
                : 4;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final brand in featured)
                  SizedBox(
                    width: (box.maxWidth - 8 * (columns - 1)) / columns,
                    child: _BrandCard(
                      brand,
                      brands[brand]!,
                      () => onPick(brand: brand),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        Text('What needs fixing?', style: text.titleLarge),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 600 ? 4 : 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final entry in _repairs.entries)
                  if (supported.contains(entry.key))
                    SizedBox(
                      width: (box.maxWidth - 10 * (columns - 1)) / columns,
                      child: _RepairCard(
                        title: entry.value.$1,
                        photo: entry.value.$2,
                        onTap: () => onPick(issueId: entry.key),
                      ),
                    ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Card(
          margin: EdgeInsets.zero,
          color: _tintedSurface,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: const _CompareIcon(
              Icons.storefront_outlined,
              branded: true,
            ),
            title: const Text('Find a shop in Mumbai'),
            subtitle: const Text('Search by area or PIN code'),
            trailing: const Icon(Icons.arrow_forward_rounded, color: pine),
            onTap: onShops,
          ),
        ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact =
          box.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 18;
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              left: box.maxWidth * .10,
              right: -box.maxWidth * .40,
              child: const _Photo('mumbai-repair-shop.jpg'),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xff093f38),
                      const Color(0xff095246),
                      compact
                          ? const Color(0xad093f38)
                          : const Color(0x10093f38),
                    ],
                    stops: const [0, .30, .73],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Repair or\nreplace?',
                    style: TextStyle(
                      fontSize: compact ? 28 : 35,
                      height: 1.04,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Compare listed prices\nand your shop quote.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.32,
                      color: Color(0xffdcf6eb),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: onPick,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffbcf6d9),
                      foregroundColor: const Color(0xff083d32),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                    label: const Text(
                      'Choose phone',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _BrandCard extends StatelessWidget {
  const _BrandCard(this.brand, this.count, this.onTap);
  final String brand;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mark = switch (brand) {
      'Apple' => const Icon(Icons.apple, size: 34, color: _ink),
      'Samsung' => const FittedBox(
        child: Text(
          'SAMSUNG',
          style: TextStyle(
            color: Color(0xffa6b8ff),
            fontWeight: FontWeight.w900,
            letterSpacing: .5,
          ),
        ),
      ),
      'Google' => const Text(
        'G',
        style: TextStyle(
          fontSize: 29,
          height: 1,
          fontWeight: FontWeight.w900,
          color: Color(0xff8ab9ff),
        ),
      ),
      'OnePlus' => const Text(
        '1+',
        style: TextStyle(
          fontSize: 26,
          height: 1,
          fontWeight: FontWeight.w900,
          color: Color(0xffff8e96),
        ),
      ),
      _ => const Icon(Icons.phone_android_rounded, color: pine),
    };
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            children: [
              SizedBox(
                height: 36,
                child: Center(child: FittedBox(child: mark)),
              ),
              const SizedBox(height: 6),
              Text(
                brand,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                count == 1 ? '1 option' : '$count options',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RepairCard extends StatelessWidget {
  const _RepairCard({
    required this.title,
    required this.photo,
    required this.onTap,
  });
  final String title;
  final String photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      child: Column(
        children: [
          _Photo(photo, height: 82),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: pine),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _StartSelection extends StatelessWidget {
  const _StartSelection({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _PhotoHeader('phone-repair.png', 'Compare your options'),
      const SizedBox(height: 14),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select a phone and issue',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Check repair, refurbished and new prices side by side. You can add a quote from a shop.',
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.search_rounded),
                label: const Text('Choose phone'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _DevicePicker extends StatefulWidget {
  const _DevicePicker({
    required this.phones,
    this.phone,
    this.brand,
    this.issueId,
  });
  final List<Json> phones;
  final Json? phone;
  final String? brand;
  final String? issueId;

  @override
  State<_DevicePicker> createState() => _DevicePickerState();
}

class _DevicePickerState extends State<_DevicePicker> {
  late Json? phone = widget.phone;
  late String? brand = widget.brand;
  late String? shortcut = widget.phone == null ? widget.issueId : null;
  String query = '';

  Json? _matchingIssue(Json device) => (device['issues'] as List)
      .cast<Json>()
      .where((issue) => issue['id'] == shortcut)
      .firstOrNull;

  void _selectPhone(Json device) {
    final issue = _matchingIssue(device);
    if (issue != null) {
      Navigator.pop(context, (phone: device, issue: issue));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      phone = device;
      query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = phone;
    final text = Theme.of(context).textTheme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .81,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
                child: Row(
                  children: [
                    if (selected != null)
                      IconButton(
                        tooltip: 'Change phone',
                        onPressed: () => setState(() => phone = null),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    Expanded(
                      child: Text(
                        selected == null
                            ? 'Choose phone'
                            : 'What needs fixing?',
                        style: text.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: selected == null ? _phoneList() : _issueList(selected),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _phoneList() {
    final terms = query.toLowerCase().trim().split(RegExp(r'\s+'));
    final eligible = widget.phones.where(
      (device) => shortcut == null || _matchingIssue(device) != null,
    );
    final brands =
        eligible.map((device) => device['brand'] as String).toSet().toList()
          ..sort();
    final results = eligible.where((device) {
      final name = (device['name'] as String).toLowerCase();
      return (brand == null || device['brand'] == brand) &&
          terms.every(name.contains);
    }).toList()..sort((a, b) => (a['name'] as String).compareTo(b['name']));
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (value) => setState(() => query = value),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search brand, model or storage',
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Row(
              spacing: 8,
              children: [
                if (shortcut != null)
                  InputChip(
                    label: Text(_repairs[shortcut]!.$1),
                    onDeleted: () => setState(() => shortcut = null),
                  ),
                ChoiceChip(
                  label: const Text('All brands'),
                  selected: brand == null,
                  onSelected: (_) => setState(() => brand = null),
                ),
                for (final item in [
                  if (brand != null) brand!,
                  ...brands.where((b) => b != brand),
                ])
                  ChoiceChip(
                    label: Text(item),
                    selected: brand == item,
                    showCheckmark: false,
                    onSelected: (value) =>
                        setState(() => brand = value ? item : null),
                  ),
              ],
            ),
          ),
        ),
        if (results.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No matching phone. Try another model or clear a filter.',
              ),
            ),
          ),
        SliverList.builder(
          itemCount: results.length,
          itemBuilder: (context, index) {
            final device = results[index];
            final name = (device['name'] as String).split(' · ');
            return ListTile(
              leading: const _CompareIcon(Icons.smartphone_rounded),
              title: Text(name.first),
              subtitle: name.length > 1 ? Text(name.last) : null,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _selectPhone(device),
            );
          },
        ),
      ],
    );
  }

  Widget _issueList(Json device) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    children: [
      _PhotoHeader('repair-mat.png', device['name']),
      const SizedBox(height: 12),
      for (final issue in (device['issues'] as List).cast<Json>())
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 5,
          ),
          leading: _IssuePhoto(issue['id']),
          title: Text(issue['label']),
          trailing: issue['id'] == widget.issueId && widget.phone == device
              ? const Icon(Icons.check_circle, color: pine)
              : const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.pop(context, (phone: device, issue: issue)),
        ),
    ],
  );
}
