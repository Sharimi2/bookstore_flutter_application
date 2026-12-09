part of 'store_screen.dart';

mixin _ProfileSection on State<StoreScreen> {
  StoreService get _store;
  Future<void> _run(Future<void> Function() action);

  Widget _profileTab(Map<String, dynamic> profile) => _ProfilePanel(
    profile: profile,
    onSave: (name, phone, address, payment) => _run(
      () => _store.updateProfile(
        widget.user.uid,
        displayName: name,
        phone: phone,
        shippingAddress: address,
        demoPaymentLabel: payment,
      ),
    ),
    onSignOut: () => _run(FirebaseAuth.instance.signOut),
  );
}

class _ProfilePanel extends StatefulWidget {
  const _ProfilePanel({
    required this.profile,
    required this.onSave,
    required this.onSignOut,
  });

  final Map<String, dynamic> profile;
  final Future<void> Function(
    String name,
    String phone,
    Map<String, String> address,
    String payment,
  )
  onSave;
  final Future<void> Function() onSignOut;

  @override
  State<_ProfilePanel> createState() => _ProfilePanelState();
}

class _ProfilePanelState extends State<_ProfilePanel> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _line1;
  late final TextEditingController _city;
  late final TextEditingController _postalCode;
  late final TextEditingController _country;
  String _payment = 'Demo checkout (no charge)';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final address = widget.profile['shippingAddress'] as Map? ?? const {};
    _name = TextEditingController(
      text: widget.profile['displayName'] as String? ?? '',
    );
    _phone = TextEditingController(
      text: widget.profile['phone'] as String? ?? '',
    );
    _line1 = TextEditingController(text: address['line1'] as String? ?? '');
    _city = TextEditingController(text: address['city'] as String? ?? '');
    _postalCode = TextEditingController(
      text: address['postalCode'] as String? ?? '',
    );
    _country = TextEditingController(text: address['country'] as String? ?? '');
    final savedPayment = widget.profile['demoPaymentLabel'] as String?;
    if (savedPayment != null && _paymentOptions.contains(savedPayment)) {
      _payment = savedPayment;
    }
  }

  static const _paymentOptions = [
    'Demo checkout (no charge)',
    'Demo voucher (no charge)',
  ];

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _line1.dispose();
    _city.dispose();
    _postalCode.dispose();
    _country.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Your profile', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 5),
      Text(widget.profile['email'] as String? ?? ''),
      const SizedBox(height: 18),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Name'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        decoration: const InputDecoration(labelText: 'Phone (optional)'),
      ),
      const SizedBox(height: 18),
      Text('Shipping address', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 10),
      TextField(
        controller: _line1,
        decoration: const InputDecoration(labelText: 'Street address'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _city,
        decoration: const InputDecoration(labelText: 'City'),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _postalCode,
              decoration: const InputDecoration(labelText: 'Postal code'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _country,
              decoration: const InputDecoration(labelText: 'Country'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      DropdownButtonFormField<String>(
        initialValue: _payment,
        decoration: const InputDecoration(labelText: 'Demo payment option'),
        items: _paymentOptions
            .map(
              (option) => DropdownMenuItem(value: option, child: Text(option)),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _payment = value);
        },
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'These are demo labels only. The app does not collect card details or process payments.',
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() => _saving = true);
                try {
                  await widget.onSave(_name.text.trim(), _phone.text.trim(), {
                    'line1': _line1.text.trim(),
                    'city': _city.text.trim(),
                    'postalCode': _postalCode.text.trim(),
                    'country': _country.text.trim(),
                  }, _payment);
                } finally {
                  if (mounted) setState(() => _saving = false);
                }
              },
        child: _saving
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Save profile'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async => widget.onSignOut(),
        icon: const Icon(Icons.logout),
        label: const Text('Sign out'),
      ),
    ],
  );
}
