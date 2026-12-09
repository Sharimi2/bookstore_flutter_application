part of 'store_screen.dart';

mixin _OrdersSection on State<StoreScreen> {
  StoreService get _store;

  Widget _ordersTab() =>
      StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: _store.watchUserOrders(widget.user.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _emptyState('Orders unavailable', '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final orders = [...snapshot.data!]
            ..sort((a, b) => _orderTime(b).compareTo(_orderTime(a)));
          if (orders.isEmpty) {
            return _emptyState(
              'No orders yet.',
              'Your order history and delivery updates will appear here.',
              icon: Icons.local_shipping_outlined,
            );
          }
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                'Order history',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              for (final order in orders) _OrderCard(order: order),
            ],
          );
        },
      );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, this.admin = false, this.onStatus});

  final QueryDocumentSnapshot<Map<String, dynamic>> order;
  final bool admin;
  final ValueChanged<String>? onStatus;

  @override
  Widget build(BuildContext context) {
    final data = order.data();
    final items = data['items'] as List<dynamic>? ?? const [];
    final status = data['status'] as String? ?? 'pending';
    final date = _orderTime(order);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order ${order.id.substring(0, order.id.length < 8 ? order.id.length : 8)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (admin)
                  PopupMenuButton<String>(
                    tooltip: 'Update delivery status',
                    initialValue: status,
                    onSelected: onStatus,
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'pending', child: Text('Pending')),
                      PopupMenuItem(
                        value: 'processing',
                        child: Text('Processing'),
                      ),
                      PopupMenuItem(value: 'shipped', child: Text('Shipped')),
                      PopupMenuItem(
                        value: 'delivered',
                        child: Text('Delivered'),
                      ),
                      PopupMenuItem(
                        value: 'cancelled',
                        child: Text('Cancelled'),
                      ),
                    ],
                    child: Chip(label: Text(_statusLabel(status))),
                  )
                else
                  Chip(label: Text(_statusLabel(status))),
              ],
            ),
            Text('${date.year}-${_two(date.month)}-${_two(date.day)}'),
            const SizedBox(height: 8),
            for (final item in items)
              if (item is Map)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${item['title'] ?? 'Book'}  ×${item['quantity'] ?? 1}',
                  ),
                ),
            const SizedBox(height: 4),
            Text(
              'Total ${_money((data['total'] as num?)?.toDouble() ?? 0)}  ·  Demo checkout',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 7),
            Text(
              'Delivery: ${_statusDescription(status)}',
              style: const TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
