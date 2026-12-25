import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_stock_movement_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/supply_inventory_provider.dart';
import 'package:strayspark/routes/app_routes.dart';
import 'package:strayspark/services/supply_service.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class FoodInventoryScreen extends StatefulWidget {
  const FoodInventoryScreen({
    super.key,
    required this.authProvider,
    required this.inventoryProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final SupplyInventoryProvider inventoryProvider;
  final bool showScaffold;

  @override
  State<FoodInventoryScreen> createState() => _FoodInventoryScreenState();
}

class _FoodInventoryScreenState extends State<FoodInventoryScreen> {
  bool _showLowStock = false;

  AuthUser? get _user => widget.authProvider.currentUser;

  bool get _isAdmin => _user?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = _user;
    if (user != null) await widget.inventoryProvider.load(user);
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.inventoryProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) return SafeArea(child: content);
    return Scaffold(
      appBar: AppBar(title: const Text('Food inventory')),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    final user = _user;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in to view food stock',
        description: 'Food inventory is available to signed-in users.',
        icon: Icons.lock_outline_rounded,
      );
    }
    final provider = widget.inventoryProvider;
    if (provider.isLoading && provider.items.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading food inventory');
    }
    if (provider.hasError && provider.items.isEmpty) {
      return AppErrorState(
        title: 'Unable to load food inventory',
        message: provider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }
    final items = _showLowStock
        ? provider.items.where((item) => item.isLowStock).toList()
        : provider.items;
    final lowCount = provider.items.where((item) => item.isLowStock).length;
    final availableCount = provider.items
        .where((item) => item.quantity > 0 && !item.isExpired)
        .length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          Text(
            'Food inventory',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            _isAdmin
                ? 'Track food stock by feeding point and record every addition or use.'
                : 'Check available food stock at approved feeding points.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: _InventorySummary(
                  label: 'Available items',
                  value: '$availableCount',
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: _InventorySummary(
                  label: 'Low stock',
                  value: '$lowCount',
                  icon: Icons.warning_amber_rounded,
                  emphasized: lowCount > 0,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('All items')),
                    ButtonSegment(value: true, label: Text('Low stock')),
                  ],
                  selected: {_showLowStock},
                  onSelectionChanged: (selected) {
                    setState(() => _showLowStock = selected.first);
                  },
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              IconButton(
                tooltip: 'Refresh inventory',
                onPressed: () => unawaited(_load()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (_isAdmin) ...[
            const SizedBox(height: AppConstants.spacingSm),
            FilledButton.icon(
              onPressed: () => _openItemForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add food item'),
            ),
          ],
          if (_isAdmin || _user?.role == DashboardRole.volunteer) ...[
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.supplyRequests),
              icon: const Icon(Icons.local_shipping_outlined),
              label: Text(
                _isAdmin
                    ? 'Supply requests & deliveries'
                    : 'Report shortage / supply requests',
              ),
            ),
          ],
          if (provider.hasError) ...[
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              provider.error!.message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: AppConstants.spacingMd),
          if (items.isEmpty)
            AppEmptyState(
              title: _showLowStock ? 'No low-stock items' : 'No food items yet',
              description: _showLowStock
                  ? 'Food stock is above its low-stock thresholds.'
                  : _isAdmin
                  ? 'Add an item to start tracking food stock.'
                  : 'No food stock has been recorded at approved locations.',
              icon: _showLowStock
                  ? Icons.check_circle_outline_rounded
                  : Icons.inventory_2_outlined,
            )
          else
            for (final item in items) ...[
              _FoodItemCard(
                item: item,
                isAdmin: _isAdmin,
                onEdit: () => _openItemForm(item),
                onAddStock: () =>
                    _adjustStock(item, SupplyStockAction.addition),
                onUseStock: () => _adjustStock(item, SupplyStockAction.usage),
                onHistory: () => _showHistory(item),
                onDelete: () => _deleteItem(item),
              ),
              const SizedBox(height: AppConstants.spacingSm),
            ],
          const SizedBox(height: AppConstants.spacingLg),
        ],
      ),
    );
  }

  Future<void> _openItemForm([SupplyInventoryModel? existing]) async {
    final user = _user;
    if (user == null || !_isAdmin) return;
    if (existing == null) {
      final locationsResult = await widget.inventoryProvider.loadLocations(
        user,
      );
      if (!mounted) return;
      if (locationsResult case Failure(:final error)) {
        _showMessage(error.message);
        return;
      }
      if (widget.inventoryProvider.locations.isEmpty) {
        _showMessage(
          'Add an active, approved feeding point before adding stock.',
        );
        return;
      }
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _FoodItemForm(
          locations: widget.inventoryProvider.locations,
          authenticatedUserId: user.id,
          existing: existing,
          onSave: (item) async {
            final result = await widget.inventoryProvider.saveItem(
              admin: user,
              item: item,
            );
            if (!mounted) return result;
            if (result case Success<SupplyInventoryModel>()) {
              Navigator.of(this.context).pop();
              _showMessage(
                existing == null ? 'Food item added.' : 'Food item updated.',
              );
            }
            return result;
          },
        ),
      ),
    );
  }

  Future<void> _adjustStock(
    SupplyInventoryModel item,
    SupplyStockAction action,
  ) async {
    final user = _user;
    if (user == null || !_isAdmin) return;
    final values = await showDialog<_StockEntry>(
      context: context,
      builder: (context) => _StockEntryDialog(item: item, action: action),
    );
    if (values == null) return;
    final result = await widget.inventoryProvider.adjustStock(
      admin: user,
      inventoryItemId: item.id,
      quantity: values.quantity,
      action: action,
      notes: values.notes,
    );
    if (!mounted) return;
    switch (result) {
      case Success<SupplyInventoryModel>():
        _showMessage(
          action == SupplyStockAction.addition
              ? 'Stock addition recorded.'
              : 'Stock usage recorded.',
        );
      case Failure<SupplyInventoryModel>(:final error):
        _showMessage(error.message);
    }
  }

  Future<void> _deleteItem(SupplyInventoryModel item) async {
    final user = _user;
    if (user == null || !_isAdmin || item.quantity != 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete food item?'),
        content: Text(
          'Delete ${item.itemName}? Its stock movement history will remain in the database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep item'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await widget.inventoryProvider.deleteItem(
      admin: user,
      inventoryItemId: item.id,
    );
    if (!mounted) return;
    switch (result) {
      case Success<void>():
        _showMessage('Food item deleted.');
      case Failure<void>(:final error):
        _showMessage(error.message);
    }
  }

  Future<void> _showHistory(SupplyInventoryModel item) async {
    final user = _user;
    if (user == null) return;
    final result = await widget.inventoryProvider.loadHistory(
      viewer: user,
      inventoryItemId: item.id,
    );
    if (!mounted) return;
    if (result case Failure(:final error)) {
      _showMessage(error.message);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${item.itemName} history'),
        content: SizedBox(
          width: 440,
          child: widget.inventoryProvider.history.isEmpty
              ? const Text('No stock changes have been recorded.')
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.inventoryProvider.history.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final movement = widget.inventoryProvider.history[index];
                    final added = movement.action == SupplyStockAction.addition;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        added
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: added
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.error,
                      ),
                      title: Text(
                        '${added ? 'Added' : 'Used'} '
                        '${_formatQuantity(movement.quantity)} ${movement.unit}',
                      ),
                      subtitle: Text(
                        '${_formatDateTime(movement.createdAt)} · '
                        '${movement.actorName}'
                        '${movement.notes == null ? '' : '\n${movement.notes}'}',
                      ),
                      trailing: Text(
                        'Balance\n${_formatQuantity(movement.balanceAfter)}',
                        textAlign: TextAlign.end,
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _InventorySummary extends StatelessWidget {
  const _InventorySummary({
    required this.label,
    required this.value,
    required this.icon,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      child: Row(
        children: [
          Icon(
            icon,
            color: emphasized ? colorScheme.error : colorScheme.primary,
          ),
          const SizedBox(width: AppConstants.spacingSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: Theme.of(context).textTheme.titleLarge),
                Text(label, style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodItemCard extends StatelessWidget {
  const _FoodItemCard({
    required this.item,
    required this.isAdmin,
    required this.onEdit,
    required this.onAddStock,
    required this.onUseStock,
    required this.onHistory,
    required this.onDelete,
  });

  final SupplyInventoryModel item;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onAddStock;
  final VoidCallback onUseStock;
  final VoidCallback onHistory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final category = SupplyInventoryModel.categories[item.category] ?? 'Other';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                child: Icon(Icons.restaurant_rounded, color: colors.primary),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.itemName,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$category · ${item.feedingPointName ?? 'Feeding point'}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (item.isExpired)
                const _InventoryBadge(label: 'Expired', isWarning: true)
              else if (item.isLowStock)
                const _InventoryBadge(label: 'Low stock', isWarning: true),
              if (isAdmin)
                PopupMenuButton<String>(
                  tooltip: 'Food item actions',
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        onEdit();
                      case 'history':
                        onHistory();
                      case 'delete':
                        onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit item'),
                    ),
                    const PopupMenuItem(
                      value: 'history',
                      child: Text('Stock history'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      enabled: item.quantity == 0,
                      child: const Text('Delete item'),
                    ),
                  ],
                  icon: const Icon(Icons.more_vert_rounded),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            '${_formatQuantity(item.quantity)} ${item.unit}',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: item.isLowStock ? colors.error : colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'Low-stock threshold: ${_formatQuantity(item.lowStockThreshold)} ${item.unit}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (item.expiryDate case final expiry?) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              '${item.isExpired ? 'Expired' : 'Expires'} ${_formatDate(expiry)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: item.isExpired ? colors.error : colors.onSurfaceVariant,
              ),
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: AppConstants.spacingSm),
            Wrap(
              spacing: AppConstants.spacingSm,
              runSpacing: AppConstants.spacingXs,
              children: [
                OutlinedButton.icon(
                  onPressed: onAddStock,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add stock'),
                ),
                OutlinedButton.icon(
                  onPressed: item.quantity > 0 ? onUseStock : null,
                  icon: const Icon(Icons.remove_rounded),
                  label: const Text('Record usage'),
                ),
                TextButton.icon(
                  onPressed: onHistory,
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('History'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InventoryBadge extends StatelessWidget {
  const _InventoryBadge({required this.label, required this.isWarning});

  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      backgroundColor: isWarning
          ? colors.errorContainer
          : colors.secondaryContainer,
      labelStyle: TextStyle(
        color: isWarning
            ? colors.onErrorContainer
            : colors.onSecondaryContainer,
      ),
    );
  }
}

class _FoodItemForm extends StatefulWidget {
  const _FoodItemForm({
    required this.locations,
    required this.authenticatedUserId,
    required this.onSave,
    this.existing,
  });

  final List<SupplyLocationOption> locations;
  final String authenticatedUserId;
  final SupplyInventoryModel? existing;
  final Future<Result<SupplyInventoryModel>> Function(SupplyInventoryModel item)
  onSave;

  @override
  State<_FoodItemForm> createState() => _FoodItemFormState();
}

class _FoodItemFormState extends State<_FoodItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _quantityController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _openingStockController;
  late String _locationId;
  late String _category;
  DateTime? _expiryDate;
  bool _saving = false;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.itemName ?? '');
    _unitController = TextEditingController(text: existing?.unit ?? 'kg');
    _quantityController = TextEditingController(
      text: _formatQuantity(existing?.quantity ?? 0),
    );
    _thresholdController = TextEditingController(
      text: _formatQuantity(existing?.lowStockThreshold ?? 0),
    );
    _openingStockController = TextEditingController(text: '0');
    _locationId = existing?.feedingPointId ?? widget.locations.first.id;
    _category = existing?.category ?? 'dry_food';
    _expiryDate = existing?.expiryDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _quantityController.dispose();
    _thresholdController.dispose();
    _openingStockController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          AppConstants.spacingSm,
          AppConstants.spacingMd,
          AppConstants.spacingMd + insets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isNew ? 'Add food item' : 'Edit food item',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Expanded(
                child: ListView(
                  children: [
                    if (_isNew)
                      DropdownButtonFormField<String>(
                        initialValue: _locationId,
                        decoration: const InputDecoration(
                          labelText: 'Feeding point',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final location in widget.locations)
                            DropdownMenuItem(
                              value: location.id,
                              child: Text(
                                location.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _locationId = value);
                          }
                        },
                      )
                    else
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Feeding point',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          widget.existing!.feedingPointName ??
                              'Feeding point ${widget.existing!.feedingPointId}',
                        ),
                      ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Food item name',
                        border: OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter a food item name.'
                          : null,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final entry
                            in SupplyInventoryModel.categories.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _category = value);
                      },
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextFormField(
                      controller: _unitController,
                      decoration: const InputDecoration(
                        labelText: 'Unit (kg, bag, can...)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter a stock unit.'
                          : null,
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    if (_isNew)
                      TextFormField(
                        controller: _openingStockController,
                        decoration: const InputDecoration(
                          labelText: 'Starting quantity',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) =>
                            _validateQuantity(value, allowZero: true),
                      )
                    else
                      TextFormField(
                        controller: _quantityController,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Current quantity',
                          helperText:
                              'Change stock using Add stock or Record usage.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    const SizedBox(height: AppConstants.spacingSm),
                    TextFormField(
                      controller: _thresholdController,
                      decoration: const InputDecoration(
                        labelText: 'Low-stock threshold',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) =>
                          _validateQuantity(value, allowZero: true),
                    ),
                    const SizedBox(height: AppConstants.spacingSm),
                    OutlinedButton.icon(
                      onPressed: _chooseExpiry,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        _expiryDate == null
                            ? 'Set expiry date (optional)'
                            : 'Expires ${_formatDate(_expiryDate!)}',
                      ),
                    ),
                    if (_expiryDate != null)
                      TextButton(
                        onPressed: () => setState(() => _expiryDate = null),
                        child: const Text('Clear expiry date'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isNew ? 'Add item' : 'Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseExpiry() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 30),
    );
    if (selected != null) setState(() => _expiryDate = selected);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final existing = widget.existing;
    final quantity = _isNew
        ? double.parse(_openingStockController.text.trim())
        : existing!.quantity;
    setState(() => _saving = true);
    final result = await widget.onSave(
      SupplyInventoryModel(
        id: existing?.id ?? '',
        feedingPointId: _locationId,
        itemName: _nameController.text.trim(),
        category: _category,
        quantity: quantity,
        unit: _unitController.text.trim(),
        lowStockThreshold: double.parse(_thresholdController.text.trim()),
        expiryDate: _expiryDate,
        updatedByUserId: widget.authenticatedUserId,
      ),
    );
    if (!mounted) return;
    if (result case Failure(:final error)) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _StockEntry {
  const _StockEntry({required this.quantity, this.notes});

  final double quantity;
  final String? notes;
}

class _StockEntryDialog extends StatefulWidget {
  const _StockEntryDialog({required this.item, required this.action});

  final SupplyInventoryModel item;
  final SupplyStockAction action;

  @override
  State<_StockEntryDialog> createState() => _StockEntryDialogState();
}

class _StockEntryDialogState extends State<_StockEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();

  bool get _isAddition => widget.action == SupplyStockAction.addition;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isAddition ? 'Add stock' : 'Record food usage'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.item.itemName}: ${_formatQuantity(widget.item.quantity)} '
            '${widget.item.unit} available',
          ),
          const SizedBox(height: AppConstants.spacingSm),
          TextFormField(
            controller: _quantityController,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Quantity (${widget.item.unit})',
              border: const OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (value) {
              final parsed = double.tryParse(value?.trim() ?? '');
              if (parsed == null || !parsed.isFinite || parsed <= 0) {
                return 'Enter a quantity greater than zero.';
              }
              if (!_isAddition && parsed > widget.item.quantity) {
                return 'Cannot use more than the available stock.';
              }
              return null;
            },
          ),
          const SizedBox(height: AppConstants.spacingSm),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            _StockEntry(
              quantity: double.parse(_quantityController.text.trim()),
              notes: _notesController.text.trim().isEmpty
                  ? null
                  : _notesController.text.trim(),
            ),
          );
        },
        child: Text(_isAddition ? 'Add stock' : 'Record usage'),
      ),
    ],
  );
}

String? _validateQuantity(String? value, {required bool allowZero}) {
  final parsed = double.tryParse(value?.trim() ?? '');
  if (parsed == null ||
      !parsed.isFinite ||
      (allowZero ? parsed < 0 : parsed <= 0)) {
    return allowZero
        ? 'Enter a finite quantity that is zero or greater.'
        : 'Enter a finite quantity greater than zero.';
  }
  return null;
}

String _formatQuantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

String _formatDate(DateTime value) =>
    '${value.month.toString().padLeft(2, '0')}/'
    '${value.day.toString().padLeft(2, '0')}/${value.year}';

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${_formatDate(local)} · $hour:$minute $period';
}
