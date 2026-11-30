/// MODULE: Products page — the catalogue in Firestore: search, filter by
/// category or low stock, add, edit (price, discount, stock, photo…) and
/// delete products. Changes reach shoppers' phones on their next refresh.
///
/// Contains: ProductsPage, _ProductRow, _ProductDialog.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../data/admin_data.dart';
import '../widgets/admin_widgets.dart';

class ProductsPage extends StatefulWidget {
  final AdminData data;
  const ProductsPage({super.key, required this.data});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  String query = '';
  String? category;
  bool lowOnly = false;

  bool _matches(Product p) {
    if (category != null && p.category != category) return false;
    if (lowOnly && p.stock > AdminData.lowStock) return false;
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return p.title.toLowerCase().contains(q) ||
        p.brand.toLowerCase().contains(q) ||
        '${p.id}' == q;
  }

  Future<void> _edit([Product? p]) => showDialog<void>(
    context: context,
    builder: (_) => _ProductDialog(data: widget.data, product: p),
  );

  Future<void> _delete(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text(
          '"${p.title}" disappears from the shop. Past orders keep their copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.data.repo.deleteProduct(p.id);
      if (mounted) adminToast(context, 'Deleted "${p.title}".');
    } catch (e) {
      if (mounted) adminToast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return ListenableBuilder(
      listenable: data,
      builder: (context, _) {
        if (!data.productsLoaded) {
          return const Center(child: CircularProgressIndicator());
        }
        final shown = data.products.where(_matches).toList();
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _edit,
            icon: const Icon(Icons.add),
            label: const Text('Add product'),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Products (${data.products.length})',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 320,
                          child: TextField(
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Search name, brand or id',
                            ),
                            onChanged: (v) => setState(() => query = v.trim()),
                          ),
                        ),
                        SizedBox(
                          width: 240,
                          child: DropdownButtonFormField<String?>(
                            initialValue: category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All categories'),
                              ),
                              for (final c in categories)
                                DropdownMenuItem(
                                  value: c.id,
                                  child: Text(c.name),
                                ),
                            ],
                            onChanged: (v) => setState(() => category = v),
                          ),
                        ),
                        FilterChip(
                          label: Text('Low stock (≤ ${AdminData.lowStock})'),
                          selected: lowOnly,
                          onSelected: (v) => setState(() => lowOnly = v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: shown.isEmpty
                    ? const AdminMessage(
                        Icons.inventory_2_outlined,
                        'No products match.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: shown.length,
                        itemBuilder: (_, i) => _ProductRow(
                          product: shown[i],
                          onEdit: () => _edit(shown[i]),
                          onDelete: () => _delete(shown[i]),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _ProductRow({
    required this.product,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = product;
    final stockColor = p.stock == 0
        ? AppColors.rose
        : p.stock <= AdminData.lowStock
        ? AppColors.gold
        : AppColors.textDim;
    return Card(
      color: AppColors.glassFill,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.glassBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 56,
                  height: 56,
                  color: const Color(0xFFF7F4F0),
                  padding: const EdgeInsets.all(4),
                  child: p.thumbnail.isEmpty
                      ? const Icon(Icons.image_outlined, color: Colors.grey)
                      : Image.network(
                          p.thumbnail,
                          fit: BoxFit.contain,
                          cacheWidth: 128,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.grey,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '#${p.id} · ${categoryOf(p.category).name}'
                      '${p.brand.isEmpty ? '' : ' · ${p.brand}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    taka(p.price),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (p.discount > 0)
                    Text(
                      '${p.discount}% off',
                      style: const TextStyle(
                        color: AppColors.mint,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 84,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      p.stock == 0 ? 'Sold out' : '${p.stock} in stock',
                      style: TextStyle(
                        color: stockColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      '${compact(p.soldCount)} sold',
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductDialog extends StatefulWidget {
  final AdminData data;
  final Product? product;
  const _ProductDialog({required this.data, this.product});

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _form = GlobalKey<FormState>();
  late final p = widget.product;
  late final title = TextEditingController(text: p?.title ?? '');
  late final description = TextEditingController(text: p?.description ?? '');
  late final brand = TextEditingController(text: p?.brand ?? '');
  late final price = TextEditingController(text: p == null ? '' : '${p!.price}');
  late final discount = TextEditingController(text: '${p?.discount ?? 0}');
  late final stock = TextEditingController(text: '${p?.stock ?? 10}');
  late final thumbnail = TextEditingController(text: p?.thumbnail ?? '');
  late String category = p?.category ?? categories.first.id;
  bool busy = false;

  @override
  void dispose() {
    for (final c in [title, description, brand, price, discount, stock, thumbnail]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      final id = await widget.data.repo.saveProduct(
        id: p?.id,
        title: title.text,
        description: description.text,
        category: category,
        brand: brand.text,
        price: int.parse(price.text),
        discount: int.parse(discount.text),
        stock: int.parse(stock.text),
        thumbnail: thumbnail.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      adminToast(context, p == null ? 'Added product #$id.' : 'Saved.');
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        adminToast(context, errorText(e), error: true);
      }
    }
  }

  String? _whole(String? v, {int? max}) {
    final n = int.tryParse(v?.trim() ?? '');
    if (n == null || n < 0) return 'Enter a whole number';
    if (max != null && n > max) return 'At most $max';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    return AlertDialog(
      title: Text(p == null ? 'Add product' : 'Edit #${p!.id}'),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: title,
                  maxLength: 300,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a name' : null,
                ),
                const SizedBox(height: 8),
                pair(
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setState(() => category = v ?? category),
                  ),
                  TextFormField(
                    controller: brand,
                    decoration: const InputDecoration(labelText: 'Brand'),
                  ),
                ),
                const SizedBox(height: 14),
                pair(
                  TextFormField(
                    controller: price,
                    inputFormatters: digits,
                    decoration: const InputDecoration(
                      labelText: 'Price (৳, after discount)',
                    ),
                    validator: (v) => _whole(v, max: 10000000),
                  ),
                  TextFormField(
                    controller: discount,
                    inputFormatters: digits,
                    decoration: const InputDecoration(labelText: 'Discount %'),
                    validator: (v) => _whole(v, max: 99),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: stock,
                  inputFormatters: digits,
                  decoration: const InputDecoration(labelText: 'Stock'),
                  validator: (v) => _whole(v, max: 100000),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: thumbnail,
                  decoration: const InputDecoration(
                    labelText: 'Photo URL (https://…)',
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return null;
                    final u = Uri.tryParse(s);
                    return u != null && u.isScheme('https')
                        ? null
                        : 'Use an https:// link';
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: description,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 2000,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(p == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }
}
