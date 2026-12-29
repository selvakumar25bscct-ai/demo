import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/supply_delivery_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/supply_inventory_provider.dart';
import 'package:strayspark/services/supply_service.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_card.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

class SupplyRequestsScreen extends StatefulWidget {
  const SupplyRequestsScreen({
    super.key,
    required this.authProvider,
    required this.supplyProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final SupplyInventoryProvider supplyProvider;
  final bool showScaffold;

  @override
  State<SupplyRequestsScreen> createState() => _SupplyRequestsScreenState();
}

enum _SupplyTab { requests, deliveries }

class _SupplyRequestsScreenState extends State<SupplyRequestsScreen> {
  _SupplyTab _tab = _SupplyTab.requests;
  String _statusFilter = 'all';

  AuthUser? get _user => widget.authProvider.currentUser;
  bool get _isAdmin => _user?.role == DashboardRole.administrator;
  bool get _canSubmit =>
      _user?.role == DashboardRole.volunteer ||
      _user?.role == DashboardRole.administrator;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final user = _user;
    if (user == null) return;
    await Future.wait([
      widget.supplyProvider.loadRequests(user),
      widget.supplyProvider.loadDeliveries(user),
      widget.supplyProvider.load(user),
      widget.supplyProvider.loadApprovedLocations(user),
      if (_isAdmin) widget.supplyProvider.loadActiveVolunteers(user),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.supplyProvider,
      builder: (context, _) => _buildBody(context),
    );
    if (!widget.showScaffold) return content;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supply requests'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => unawaited(_load()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: _canSubmit
          ? FloatingActionButton.extended(
              onPressed: () => _openSubmitSheet(context),
              icon: const Icon(Icons.add_shopping_cart_rounded),
              label: const Text('Report shortage'),
            )
          : null,
      body: SafeArea(child: content),
    );
  }

  Widget _buildBody(BuildContext context) {
    final user = _user;
    if (user == null) {
      return const AppEmptyState(
        title: 'Sign in required',
        description: 'Sign in to view or submit supply requests.',
        icon: Icons.lock_outline_rounded,
      );
    }
    if (user.role == DashboardRole.communityMember) {
      return const AppEmptyState(
        title: 'Volunteer & Admin access',
        description:
            'Supply requests and deliveries are managed by volunteers and administrators.',
        icon: Icons.shield_outlined,
      );
    }

    final provider = widget.supplyProvider;
    if (provider.isLoading && provider.requests.isEmpty) {
      return const AppLoadingIndicator(message: 'Loading supply requests');
    }
    if (provider.hasError && provider.requests.isEmpty) {
      return AppErrorState(
        title: 'Unable to load supply requests',
        message: provider.error!.message,
        onRetry: () => unawaited(_load()),
      );
    }

    final requests = _statusFilter == 'all'
        ? provider.requests
        : provider.requests
              .where((item) => item.status == _statusFilter)
              .toList(growable: false);

    final pendingCount = provider.requests
        .where((item) => item.status == 'pending')
        .length;
    final activeCount = provider.requests
        .where((item) => item.status == 'approved' || item.status == 'assigned')
        .length;
    final deliveredCount = provider.requests
        .where((item) => item.status == 'delivered')
        .length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          AppConstants.spacingMd,
          96,
        ),
        children: [
          Text(
            _isAdmin ? 'Supply requests & distribution' : 'My supply requests',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            _isAdmin
                ? 'Review shortages, assign volunteers, and confirm deliveries to update stock.'
                : 'Report food shortages and track approval and delivery progress.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (!widget.showScaffold && _canSubmit) ...[
            AppButton(
              label: 'Report food shortage',
              icon: Icons.add_shopping_cart_rounded,
              expanded: true,
              onPressed: () => _openSubmitSheet(context),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(label: 'Pending', value: '$pendingCount'),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: _SummaryMetric(
                  label: 'In progress',
                  value: '$activeCount',
                ),
              ),
              const SizedBox(width: AppConstants.spacingSm),
              Expanded(
                child: _SummaryMetric(
                  label: 'Delivered',
                  value: '$deliveredCount',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spacingMd),
          SegmentedButton<_SupplyTab>(
            segments: const [
              ButtonSegment(
                value: _SupplyTab.requests,
                label: Text('Requests'),
                icon: Icon(Icons.assignment_outlined),
              ),
              ButtonSegment(
                value: _SupplyTab.deliveries,
                label: Text('Deliveries'),
                icon: Icon(Icons.local_shipping_outlined),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (selection) {
              setState(() => _tab = selection.first);
            },
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (_tab == _SupplyTab.requests) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in const [
                    ('all', 'All'),
                    ('pending', 'Pending'),
                    ('approved', 'Approved'),
                    ('assigned', 'Assigned'),
                    ('delivered', 'Delivered'),
                    ('rejected', 'Rejected'),
                  ]) ...[
                    FilterChip(
                      label: Text(filter.$2),
                      selected: _statusFilter == filter.$1,
                      onSelected: (_) =>
                          setState(() => _statusFilter = filter.$1),
                    ),
                    const SizedBox(width: AppConstants.spacingSm),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            if (requests.isEmpty)
              const AppEmptyState(
                title: 'No supply requests yet',
                description:
                    'Submitted food shortage requests and their statuses will appear here.',
                icon: Icons.inventory_2_outlined,
              )
            else
              for (final request in requests) ...[
                _SupplyRequestCard(
                  request: request,
                  isAdmin: _isAdmin,
                  onTap: () => _openDetailsSheet(context, request),
                  onApprove: () => _approve(request),
                  onReject: () => _openRejectDialog(request),
                  onAssign: () => _openAssignDialog(request),
                  onConfirmDelivery: () => _openConfirmDeliveryDialog(request),
                ),
                const SizedBox(height: AppConstants.spacingSm),
              ],
          ] else ...[
            if (provider.deliveries.isEmpty)
              const AppEmptyState(
                title: 'No confirmed deliveries',
                description:
                    'Confirmed distributions will be recorded here with stock balances.',
                icon: Icons.local_shipping_outlined,
              )
            else
              for (final delivery in provider.deliveries) ...[
                _DeliveryHistoryCard(delivery: delivery),
                const SizedBox(height: AppConstants.spacingSm),
              ],
          ],
        ],
      ),
    );
  }

  Future<void> _openSubmitSheet(BuildContext context) async {
    final user = _user;
    if (user == null) return;
    await widget.supplyProvider.loadApprovedLocations(user);
    if (!context.mounted) return;
    final locations = widget.supplyProvider.locations;
    if (locations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No approved active feeding points are available yet.',
          ),
        ),
      );
      return;
    }

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SubmitRequestSheet(
        locations: locations,
        onSubmit: ({
          required feedingPointId,
          required category,
          required itemName,
          required quantity,
          required unit,
          description,
        }) => widget.supplyProvider.submitRequest(
          requester: user,
          feedingPointId: feedingPointId,
          category: category,
          itemName: itemName,
          quantity: quantity,
          unit: unit,
          description: description,
        ),
      ),
    );
    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supply shortage request submitted.')),
      );
    }
  }

  Future<void> _openDetailsSheet(
    BuildContext context,
    SupplyRequestModel request,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        request.itemName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _StatusChip(status: request.status),
                  ],
                ),
                const SizedBox(height: AppConstants.spacingMd),
                _DetailLine(
                  label: 'Feeding point',
                  value: request.feedingPointName ?? '#${request.feedingPointId}',
                ),
                if (request.feedingPointAddress != null)
                  _DetailLine(
                    label: 'Address',
                    value: request.feedingPointAddress!,
                  ),
                _DetailLine(label: 'Category', value: request.categoryLabel),
                _DetailLine(
                  label: 'Quantity',
                  value: '${_fmt(request.quantity)} ${request.unit}',
                ),
                _DetailLine(
                  label: 'Requested by',
                  value: request.requesterName ?? '#${request.requestedByUserId}',
                ),
                if (request.assignedVolunteerName != null)
                  _DetailLine(
                    label: 'Assigned volunteer',
                    value: request.assignedVolunteerName!,
                  ),
                if (request.reviewerName != null)
                  _DetailLine(label: 'Reviewed by', value: request.reviewerName!),
                if (request.inventoryItemName != null)
                  _DetailLine(
                    label: 'Inventory item',
                    value: request.inventoryItemName!,
                  ),
                if (request.description != null &&
                    request.description!.isNotEmpty)
                  _DetailLine(
                    label: 'Description',
                    value: request.description!,
                  ),
                if (request.rejectionReason != null &&
                    request.rejectionReason!.isNotEmpty)
                  _DetailLine(
                    label: 'Rejection reason',
                    value: request.rejectionReason!,
                  ),
                _DetailLine(
                  label: 'Delivery confirmed',
                  value: request.deliveryConfirmed ? 'Yes' : 'No',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _approve(SupplyRequestModel request) async {
    final admin = _user;
    if (admin == null) return;
    final result = await widget.supplyProvider.approveRequest(
      admin: admin,
      requestId: request.id,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Supply request approved (stock unchanged).'),
        ),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }

  Future<void> _openRejectDialog(SupplyRequestModel request) async {
    final admin = _user;
    if (admin == null) return;
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject supply request'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Rejection reason',
              hintText: 'Explain why this request cannot be approved.',
            ),
            validator: (value) =>
                value == null || value.trim().isEmpty
                    ? 'A rejection reason is required.'
                    : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;

    final result = await widget.supplyProvider.rejectRequest(
      admin: admin,
      requestId: request.id,
      reason: reason,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supply request rejected.')),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }

  Future<void> _openAssignDialog(SupplyRequestModel request) async {
    final admin = _user;
    if (admin == null) return;
    await widget.supplyProvider.loadActiveVolunteers(admin);
    if (!mounted) return;
    final volunteers = widget.supplyProvider.volunteers;
    if (volunteers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active volunteers available.')),
      );
      return;
    }

    var selectedId = request.assignedVolunteerUserId ?? volunteers.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Assign volunteer'),
          content: DropdownButtonFormField<String>(
            initialValue: volunteers.any((v) => v.id == selectedId)
                ? selectedId
                : volunteers.first.id,
            decoration: const InputDecoration(labelText: 'Volunteer'),
            items: [
              for (final volunteer in volunteers)
                DropdownMenuItem(
                  value: volunteer.id,
                  child: Text(volunteer.fullName),
                ),
            ],
            onChanged: (value) {
              if (value != null) setDialogState(() => selectedId = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await widget.supplyProvider.assignVolunteerToRequest(
      admin: admin,
      requestId: request.id,
      volunteerUserId: selectedId,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (_) => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Volunteer assigned for delivery.')),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }

  Future<void> _openConfirmDeliveryDialog(SupplyRequestModel request) async {
    final admin = _user;
    if (admin == null) return;
    await widget.supplyProvider.load(admin);
    if (!mounted) return;
    final stockItems = widget.supplyProvider.items
        .where((item) => item.quantity > 0)
        .toList(growable: false);
    if (stockItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add food inventory stock before confirming delivery.',
          ),
        ),
      );
      return;
    }

    final matching = stockItems.where(
      (item) =>
          item.feedingPointId == request.feedingPointId &&
          item.unit.toLowerCase() == request.unit.toLowerCase(),
    );
    var selectedItemId =
        request.inventoryItemId != null &&
            stockItems.any((item) => item.id == request.inventoryItemId)
        ? request.inventoryItemId!
        : (matching.isNotEmpty ? matching.first.id : stockItems.first.id);
    final notesController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Confirm delivery'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Confirming delivery will deduct '
                '${_fmt(request.quantity)} ${request.unit} from the selected '
                'inventory item.',
              ),
              const SizedBox(height: AppConstants.spacingMd),
              DropdownButtonFormField<String>(
                initialValue: selectedItemId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Deduct from inventory',
                ),
                items: [
                  for (final item in stockItems)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        '${item.itemName} (${_fmt(item.quantity)} ${item.unit})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => selectedItemId = value);
                  }
                },
              ),
              const SizedBox(height: AppConstants.spacingMd),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Delivery notes (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    final notes = notesController.text.trim();
    notesController.dispose();
    if (confirmed != true || !mounted) return;

    final result = await widget.supplyProvider.confirmDelivery(
      admin: admin,
      requestId: request.id,
      inventoryItemId: selectedItemId,
      notes: notes,
    );
    if (!mounted) return;
    result.fold(
      onSuccess: (delivery) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Delivery confirmed. Remaining stock: '
            '${_fmt(delivery.stockBalanceAfter)} ${delivery.unit}.',
          ),
        ),
      ),
      onFailure: (error) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message))),
    );
  }
}

class _SubmitRequestSheet extends StatefulWidget {
  const _SubmitRequestSheet({
    required this.locations,
    required this.onSubmit,
  });

  final List<SupplyLocationOption> locations;
  final Future<Result<SupplyRequestModel>> Function({
    required String feedingPointId,
    required String category,
    required String itemName,
    required double quantity,
    required String unit,
    String? description,
  })
  onSubmit;

  @override
  State<_SubmitRequestSheet> createState() => _SubmitRequestSheetState();
}

class _SubmitRequestSheetState extends State<_SubmitRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _quantityController = TextEditingController();
  final _unitController = TextEditingController(text: 'kg');
  final _descriptionController = TextEditingController();
  late String _selectedLocationId = widget.locations.first.id;
  String _selectedCategory = 'dry_food';
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _itemNameController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    final quantity = double.tryParse(_quantityController.text.trim());
    if (quantity == null || !quantity.isFinite || quantity <= 0) {
      setState(() => _errorText = 'Enter a valid quantity greater than zero.');
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final result = await widget.onSubmit(
      feedingPointId: _selectedLocationId,
      category: _selectedCategory,
      itemName: _itemNameController.text.trim(),
      quantity: quantity,
      unit: _unitController.text.trim(),
      description: _descriptionController.text.trim(),
    );
    if (!mounted) return;
    switch (result) {
      case Success<SupplyRequestModel>():
        Navigator.of(context).pop(true);
      case Failure<SupplyRequestModel>(:final error):
        setState(() {
          _submitting = false;
          _errorText = error.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.spacingLg,
        0,
        AppConstants.spacingLg,
        AppConstants.spacingLg + bottomInset,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Report food shortage',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppConstants.spacingMd),
              DropdownButtonFormField<String>(
                initialValue: _selectedLocationId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Feeding point'),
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
                    setState(() => _selectedLocationId = value);
                  }
                },
              ),
              const SizedBox(height: AppConstants.spacingMd),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: const InputDecoration(labelText: 'Food category'),
                items: [
                  for (final entry in SupplyInventoryModel.categories.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedCategory = value);
                  }
                },
              ),
              const SizedBox(height: AppConstants.spacingMd),
              TextFormField(
                controller: _itemNameController,
                decoration: const InputDecoration(
                  labelText: 'Item name',
                  hintText: 'e.g. Dry dog food',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter an item name.'
                    : null,
              ),
              const SizedBox(height: AppConstants.spacingMd),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Quantity'),
                      validator: (value) {
                        final parsed = double.tryParse(value?.trim() ?? '');
                        if (parsed == null || !parsed.isFinite || parsed <= 0) {
                          return 'Must be > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppConstants.spacingMd),
                  Expanded(
                    child: TextFormField(
                      controller: _unitController,
                      decoration: const InputDecoration(
                        labelText: 'Unit',
                        hintText: 'kg / bag',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Required'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.spacingMd),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description / additional details',
                  hintText: 'Urgency, animal count, or delivery notes.',
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  _errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: AppConstants.spacingLg),
              AppButton(
                label: 'Submit request',
                icon: Icons.send_rounded,
                isLoading: _submitting,
                expanded: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupplyRequestCard extends StatelessWidget {
  const _SupplyRequestCard({
    required this.request,
    required this.isAdmin,
    required this.onTap,
    required this.onApprove,
    required this.onReject,
    required this.onAssign,
    required this.onConfirmDelivery,
  });

  final SupplyRequestModel request;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onAssign;
  final VoidCallback onConfirmDelivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.itemName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _StatusChip(status: request.status),
            ],
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            '${request.feedingPointName ?? 'Feeding point'} · '
            '${_fmt(request.quantity)} ${request.unit} · '
            '${request.categoryLabel}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (request.assignedVolunteerName != null) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              'Assigned to: ${request.assignedVolunteerName}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (request.rejectionReason != null &&
              request.rejectionReason!.isNotEmpty) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(
              'Reason: ${request.rejectionReason}',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
          if (isAdmin &&
              (request.status == 'pending' ||
                  request.status == 'approved' ||
                  request.status == 'assigned')) ...[
            const SizedBox(height: AppConstants.spacingMd),
            Wrap(
              spacing: AppConstants.spacingSm,
              runSpacing: AppConstants.spacingXs,
              children: [
                if (request.status == 'pending') ...[
                  FilledButton.tonalIcon(
                    onPressed: onApprove,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ],
                if (request.status == 'approved' ||
                    request.status == 'assigned') ...[
                  OutlinedButton.icon(
                    onPressed: onAssign,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: Text(
                      request.status == 'assigned' ? 'Reassign' : 'Assign',
                    ),
                  ),
                  if (!request.deliveryConfirmed)
                    FilledButton.icon(
                      onPressed: onConfirmDelivery,
                      icon: const Icon(Icons.local_shipping_rounded, size: 18),
                      label: const Text('Confirm delivery'),
                    ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryHistoryCard extends StatelessWidget {
  const _DeliveryHistoryCard({required this.delivery});

  final SupplyDeliveryModel delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final when = delivery.deliveredAt.toLocal();
    final dateLabel =
        '${when.year}-${when.month.toString().padLeft(2, '0')}-'
        '${when.day.toString().padLeft(2, '0')}';

    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: colors.primaryContainer,
            child: Icon(Icons.check_circle_rounded, color: colors.primary),
          ),
          const SizedBox(width: AppConstants.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${delivery.itemName} (${_fmt(delivery.quantity)} ${delivery.unit})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppConstants.spacingXs),
                Text(
                  '${delivery.feedingPointName ?? 'Feeding point'} · '
                  'Stock left: ${_fmt(delivery.stockBalanceAfter)} ${delivery.unit}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  'Delivered by ${delivery.deliveredByName ?? 'Admin'} · $dateLabel',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppConstants.spacingSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      'pending' => (colors.tertiaryContainer, colors.onTertiaryContainer),
      'approved' => (colors.secondaryContainer, colors.onSecondaryContainer),
      'assigned' => (colors.primaryContainer, colors.onPrimaryContainer),
      'delivered' => (colors.primaryContainer, colors.primary),
      'rejected' => (colors.errorContainer, colors.onErrorContainer),
      _ => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.spacingSm,
        vertical: AppConstants.spacingXs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppConstants.radiusPill),
      ),
      child: Text(
        SupplyRequestModel.labelForStatus(status),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppConstants.spacingSm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

String _fmt(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();
