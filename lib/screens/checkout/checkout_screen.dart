import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/validators.dart';
import '../../models/cart_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/checkout_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/app_image.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';
import '../../screens/orders/orders_screen.dart';
import '../../core/session/session_expiry_ui.dart';
import 'order_success_screen.dart';

/// Static suggestion chips for the free-text city field. Each chip only copies
/// text into the controller, so the submitted value is whatever the user typed.
///
/// Kept to five entries so the wrap fits two 36dp runs (80dp total) at 360x640
/// even at 1.3x text scale; a third run pushes the block past 120dp.
const List<String> citySuggestions = <String>[
  'Lahore',
  'Karachi',
  'Multan',
  'Islamabad',
  'Rawalpindi',
];

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _postalController = TextEditingController();

  final _mobileController = TextEditingController();
  final _cnicController = TextEditingController();

  /// 0 = Address, 1 = Payment, 2 = Review. Form state and controllers are shared
  /// across steps; only the rendered body changes.
  int _step = 0;
  bool _isSummaryExpanded = false;

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (auth.user != null) {
      _nameController.text = auth.user!.fullName;
      _emailController.text = auth.user!.email;
      if (auth.user!.phone != null) _phoneController.text = auth.user!.phone!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _cityController.dispose();
    _postalController.dispose();
    _mobileController.dispose();
    _cnicController.dispose();
    super.dispose();
  }

  /// Moving forward past the address step runs the exact same validators that
  /// `_submitOrder` runs, so no invalid address can ever reach Review.
  void _selectStep(int index) {
    if (index == _step) return;
    if (_step == 0 && index > 0) {
      if (!(_formKey.currentState?.validate() ?? false)) return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step = index);
  }

  void _submitOrder() async {
    if (!_formKey.currentState!.validate()) return;

    final checkout = Provider.of<CheckoutProvider>(context, listen: false);
    final cart = Provider.of<CartProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    checkout.setAddressFields(
      fullName: _nameController.text,
      email: _emailController.text,
      phone: _phoneController.text,
      street: _streetController.text,
      city: _cityController.text,
      postalCode: _postalController.text,
    );

    if (checkout.paymentMethod == 'jazzcash') {
      checkout.setWalletFields(
        mobile: _mobileController.text,
        cnic: _cnicController.text,
      );
    }

    final order = await checkout.placeOrder(cartProvider: cart);

    if (!mounted) return;

    if (order != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order)),
      );
    } else if (checkout.orderTimeoutError) {
      final messenger = rootScaffoldMessengerKey.currentState;
      final isSignedIn = auth.isAuthenticated;
      messenger?.showSnackBar(
        SnackBar(
          content: const Text(
            "We couldn't confirm your order. "
            "Check My Orders before trying again.",
          ),
          action: isSignedIn
              ? SnackBarAction(
                  label: 'My Orders',
                  onPressed: () {
                    rootNavigatorKey.currentState?.push(
                      MaterialPageRoute(
                        builder: (_) => const OrdersScreen(),
                      ),
                    );
                  },
                )
              : null,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  void _nextFocus() => FocusScope.of(context).nextFocus();

  @override
  Widget build(BuildContext context) {
    final checkout = Provider.of<CheckoutProvider>(context);
    final cart = Provider.of<CartProvider>(context);
    // While a guest-cart merge is running, the Continue /
    // Place order buttons are disabled until it finishes.
    final auth = Provider.of<AuthProvider>(context);
    final mergeRunning = auth.cartCoordinator?.isRunning ?? false;
    final primaryDisabled = checkout.isLoading || mergeRunning;

    return Scaffold(
      backgroundColor: AppColors.background,
      // The fixed bar lives inside the body on purpose: this Flutter version
      // positions `bottomNavigationBar` at the screen bottom regardless of the
      // keyboard, while the body inset does move with it.
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text('Checkout', style: AppTypography.headingMedium),
        leading: IconButton(
          tooltip: 'Go back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          _buildStepHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                AppSpacing.lg,
                AppSpacing.base,
                AppSpacing.lg,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (checkout.errorMessage != null) ...[
                      _buildErrorBanner(checkout.errorMessage!),
                      const SizedBox(height: AppSpacing.base),
                    ],
                    if (_step < 2) ...[
                      _buildSummaryPanel(cart),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey<int>(_step),
                        child: _buildStepBody(checkout, cart),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
           _buildBottomBar(checkout, cart, primaryDisabled),
        ],
      ),
    );
  }

  // ─── Step header ───────────────────────────────────────────────────────

  Widget _buildStepHeader() {
    const labels = <String>['Address', 'Payment', 'Review'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.base,
        AppSpacing.base,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 3; i++) ...[
            Flexible(flex: 3, child: _buildStepDot(i, labels[i])),
            if (i < 2) Expanded(flex: 2, child: _buildStepConnector(i)),
          ],
        ],
      ),
    );
  }

  Widget _buildStepDot(int index, String label) {
    final isDone = index < _step;
    final isCurrent = index == _step;
    final isReachable = index <= _step;

    final Color fill = isDone || isCurrent
        ? AppColors.primary
        : AppColors.surfaceAlt;
    final Color borderColor = isDone || isCurrent
        ? AppColors.primary
        : AppColors.border;
    final Color labelColor = isCurrent
        ? AppColors.navy
        : (isDone ? AppColors.primary : AppColors.textMuted);

    return InkWell(
      onTap: isReachable ? () => _selectStep(index) : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 1.4),
              ),
              child: isDone
                  ? const Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: Colors.white,
                    )
                  : Text(
                      '${index + 1}',
                      style: AppTypography.bodySmall.copyWith(
                        color: isCurrent ? Colors.white : AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                color: labelColor,
                fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepConnector(int index) {
    final isFilled = index < _step;

    return Padding(
      padding: const EdgeInsets.only(top: 27, left: 6, right: 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        height: 2,
        decoration: BoxDecoration(
          color: isFilled ? AppColors.primary : AppColors.border,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    );
  }

  // ─── Step bodies ───────────────────────────────────────────────────────

  Widget _buildStepBody(CheckoutProvider checkout, CartProvider cart) {
    switch (_step) {
      case 0:
        return _buildAddressStep();
      case 1:
        return _buildPaymentStep(checkout);
      default:
        return _buildReviewStep(checkout, cart);
    }
  }

  Widget _buildAddressStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Delivery address', style: AppTypography.headingMedium),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                controller: _nameController,
                label: 'Full name',
                hintText: 'Zeeshan Tahir',
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _nextFocus(),
                validator: (v) => Validators.validateRequired(v, 'Full Name'),
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _emailController,
                label: 'Email',
                hintText: 'Email',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _nextFocus(),
                validator: Validators.validateEmail,
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _phoneController,
                // The country code lives in the label: an inline `prefixText`
                // makes the decorator pad both sides of the prefix and pushes
                // the hint ~37dp right of every other field on the form.
                label: 'Phone number (+92)',
                hintText: '03XX XXXXXXX',
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _nextFocus(),
                validator: Validators.validatePhone,
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _streetController,
                label: 'Street address',
                hintText: 'House #, Street, Area',
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _nextFocus(),
                validator: (v) =>
                    Validators.validateRequired(v, 'Street Address'),
              ),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _cityController,
                label: 'City',
                hintText: 'City',
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _nextFocus(),
                validator: (v) => Validators.validateRequired(v, 'City'),
              ),
              const SizedBox(height: AppSpacing.sm),
              _buildCityChips(),
              const SizedBox(height: AppSpacing.md),
              CustomTextField(
                controller: _postalController,
                label: 'Postal code',
                hintText: '54000',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                validator: (v) => Validators.validateRequired(v, 'Postal Code'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCityChips() {
    return Wrap(
      key: const Key('city_chips_wrap'),
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final city in citySuggestions)
          IntrinsicWidth(
            child: Semantics(
              button: true,
              label: 'Use $city',
              child: SizedBox(
                height: 36,
                child: Material(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _cityController.text = city,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: Text(
                          city,
                          style: AppTypography.bodyMedium.copyWith(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPaymentStep(CheckoutProvider checkout) {
    final showWallet = checkout.paymentMethod == 'jazzcash';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Payment method', style: AppTypography.headingMedium),
        const SizedBox(height: AppSpacing.md),
        _paymentOption(
          id: 'cod',
          title: 'Cash on Delivery',
          subtitle: 'Pay with cash when your package arrives',
          icon: Icons.payments_outlined,
          selectedId: checkout.paymentMethod,
          onTap: () => checkout.setPaymentMethod('cod'),
        ),
        const SizedBox(height: AppSpacing.md),
        _paymentOption(
          id: 'jazzcash',
          title: 'JazzCash Mobile Wallet',
          subtitle: checkout.jazzCashOnline
              ? 'Instant debit with mobile number and MPIN'
              : 'Currently offline or under maintenance',
          icon: Icons.account_balance_wallet_outlined,
          selectedId: checkout.paymentMethod,
          disabled: !checkout.jazzCashOnline,
          onTap: () {
            if (checkout.jazzCashOnline) checkout.setPaymentMethod('jazzcash');
          },
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            axis: Axis.vertical,
            alignment: Alignment.topCenter,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: showWallet
              ? Padding(
                  key: const ValueKey<String>('wallet'),
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.base),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'JazzCash account details',
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        CustomTextField(
                          controller: _mobileController,
                          label: 'JazzCash mobile number (+92)',
                          hintText: '03XX XXXXXXX',
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          onFieldSubmitted: (_) => _nextFocus(),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        CustomTextField(
                          controller: _cnicController,
                          label: 'Last 6 digits of CNIC',
                          hintText: '123456',
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) =>
                              FocusScope.of(context).unfocus(),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey<String>('no-wallet')),
        ),
      ],
    );
  }

  Widget _buildReviewStep(CheckoutProvider checkout, CartProvider cart) {
    final paymentLabel = checkout.paymentMethod == 'jazzcash'
        ? 'JazzCash Mobile Wallet'
        : 'Cash on Delivery';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Review your order', style: AppTypography.headingMedium),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (final item in cart.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _buildReviewItem(item),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Deliver to',
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectStep(0),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                    ),
                    child: const Text('Edit'),
                  ),
                ],
              ),
              const Divider(height: AppSpacing.base, color: AppColors.border),
              _buildAddressLine(
                Icons.person_outline_rounded,
                _nameController.text,
              ),
              _buildAddressLine(Icons.phone_outlined, _phoneController.text),
              _buildAddressLine(Icons.home_outlined, _streetController.text),
              _buildAddressLine(
                Icons.location_city_outlined,
                '${_cityController.text} ${_postalController.text}'.trim(),
              ),
              _buildAddressLine(
                Icons.alternate_email_rounded,
                _emailController.text,
              ),
              _buildAddressLine(
                Icons.account_balance_wallet_outlined,
                paymentLabel,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _buildTotalsCard(cart),
      ],
    );
  }

  Widget _buildReviewItem(CartItemModel item) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
              child: AppImage(
              imageUrl: item.resolvedImage,
              fit: BoxFit.contain,
              memCacheWidth: 160,
              errorWidget: (context, url, error) => const Icon(
                Icons.devices_other_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Qty ${item.quantity}',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          CurrencyFormatter.format(item.itemTotal),
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildAddressLine(IconData icon, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Summary panel + totals ────────────────────────────────────────────

  Widget _buildSummaryPanel(CartProvider cart) {
    final count = cart.itemCount;
    final isExpanded = _isSummaryExpanded;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isSummaryExpanded = !isExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.base,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Order summary ($count ${count == 1 ? 'item' : 'items'})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    CurrencyFormatter.format(cart.grandTotal),
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 240),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                0,
                AppSpacing.base,
                AppSpacing.base,
              ),
              child: Column(
                children: [
                  const Divider(height: 1, color: AppColors.border),
                  const SizedBox(height: AppSpacing.md),
                  _summaryRow(
                    'Items (${cart.itemCount})',
                    CurrencyFormatter.format(cart.subtotal),
                  ),
                  if (cart.discount > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _summaryRow(
                      'Promo discount',
                      '-${CurrencyFormatter.format(cart.discount)}',
                      valueColor: AppColors.successText,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  _summaryRow(
                    'Delivery',
                    cart.shippingFee == 0
                        ? 'FREE'
                        : CurrencyFormatter.format(cart.shippingFee),
                    valueColor: cart.shippingFee == 0
                        ? AppColors.successText
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalsCard(CartProvider cart) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _summaryRow('Subtotal', CurrencyFormatter.format(cart.subtotal)),
          if (cart.discount > 0) ...[
            const SizedBox(height: AppSpacing.md),
            _summaryRow(
              'Discount',
              '-${CurrencyFormatter.format(cart.discount)}',
              valueColor: AppColors.successText,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _summaryRow(
            'Delivery',
            cart.shippingFee == 0
                ? 'FREE'
                : CurrencyFormatter.format(cart.shippingFee),
            valueColor: cart.shippingFee == 0 ? AppColors.successText : null,
          ),
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          _summaryRow(
            'Estimated total',
            CurrencyFormatter.format(cart.grandTotal),
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool isTotal = false,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isTotal
                ? AppTypography.headingMedium
                : AppTypography.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Text(
          value,
          style: isTotal
              ? AppTypography.price.copyWith(fontSize: 19)
              : AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? AppColors.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
        ),
      ],
    );
  }

  // ─── Payment option card ───────────────────────────────────────────────

  Widget _paymentOption({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
    required String selectedId,
    required VoidCallback onTap,
    bool disabled = false,
  }) {
    final isSelected = selectedId == id;

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? AppColors.tint : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.base),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? AppColors.primary : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: disabled
                        ? AppColors.textMuted
                        : (isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: disabled
                              ? AppColors.textMuted
                              : (isSelected
                                    ? AppColors.navy
                                    : AppColors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.bodySmall.copyWith(
                          color: disabled
                              ? AppColors.textMuted
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected ? AppColors.primary : AppColors.border,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Bottom bar ────────────────────────────────────────────────────────

  Widget _buildBottomBar(
    CheckoutProvider checkout,
    CartProvider cart,
    bool primaryDisabled,
  ) {
    final String primaryLabel;
    switch (_step) {
      case 0:
        primaryLabel = 'Continue to payment';
      case 1:
        primaryLabel = 'Continue to review';
      default:
        primaryLabel =
            'Place order · ${CurrencyFormatter.format(cart.grandTotal)}';
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          if (_step > 0) ...[
            SizedBox(
              width: 104,
              height: 52,
              child: OutlinedButton(
                onPressed: primaryDisabled
                    ? null
                    : () => _selectStep(_step - 1),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  side: const BorderSide(color: AppColors.primary, width: 1.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Back',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: CustomButton(
              text: primaryDisabled
                  ? 'Updating bag…'
                  : primaryLabel,
              height: 52,
              isLoading: primaryDisabled,
              onPressed: primaryDisabled
                  ? null
                  : () {
                      if (_step == 2) {
                        _submitOrder();
                      } else {
                        _selectStep(_step + 1);
                      }
                    },
            ),
          ),
        ],
      ),
    );
  }
}
