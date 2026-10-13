import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/app_radius.dart';
import '../../core/utils/validators.dart';
import '../../providers/cms_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();

  bool _isSending = false;
  bool _isSent = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      await ApiClient().post(
        ApiEndpoints.contact,
        data: {
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'subject': _subjectController.text.trim(),
          'message': _messageController.text.trim(),
        },
      );

      if (!mounted) return;

      setState(() {
        _isSending = false;
        _isSent = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _errorMessage = 'Could not send message. Please try again.';
      });
    }
  }

  Future<void> _openEmail(String address) async {
    final uri = Uri(scheme: 'mailto', path: address);
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  Future<void> _openPhone(String number) async {
    final uri = Uri(scheme: 'tel', path: number);
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final cms = Provider.of<CmsProvider>(context);
    final info = cms.contactInfo;
    final faqs = cms.contactFaqs;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text('Customer Support', style: AppTypography.headingMedium),
        leading: IconButton(
          tooltip: 'Go back',
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.onPrimary,
        onRefresh: () => cms.loadCmsData(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Get in touch', style: AppTypography.headingMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Questions about a product, an order or delivery? Pick a tile '
                'or send us a note below.',
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              _ContactTile(
                icon: Icons.email_outlined,
                title: 'Email us',
                value: info.email,
                footnote: 'We reply within 24 hours',
                onTap: () => _openEmail(info.email),
              ),
              const SizedBox(height: AppSpacing.md),
              _ContactTile(
                icon: Icons.phone_outlined,
                title: 'Call us',
                value: info.phone,
                footnote: info.hours,
                onTap: () => _openPhone(info.phone),
              ),
              const SizedBox(height: AppSpacing.md),
              _ContactTile(
                icon: Icons.location_on_outlined,
                title: 'Visit our store',
                value: info.address,
                footnote: 'Store location',
              ),

              if (faqs.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text('Common questions', style: AppTypography.headingMedium),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < faqs.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.sm),
                  _FaqTile(question: faqs[i].question, answer: faqs[i].answer),
                ],
              ],

              const SizedBox(height: AppSpacing.xl),
              Text('Send an inquiry', style: AppTypography.headingMedium),
              const SizedBox(height: AppSpacing.md),

              if (_isSent)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        color: AppColors.primary,
                        size: 40,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Message received',
                        style: AppTypography.headingSmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Thank you for reaching out. Our support team will '
                        'contact you shortly.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _buildForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: AppRadius.mdBorder,
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  _errorMessage!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.base),
            ],

            AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomTextField(
                    controller: _nameController,
                    label: 'Your name',
                    hintText: 'Zeeshan Tahir',
                    keyboardType: TextInputType.name,
                    autofillHints: const [AutofillHints.name],
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    validator: (v) => Validators.validateRequired(v, 'Name'),
                  ),
                  const SizedBox(height: AppSpacing.base),

                  CustomTextField(
                    controller: _emailController,
                    label: 'Email address',
                    hintText: 'name@example.com',
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    validator: Validators.validateEmail,
                  ),
                  const SizedBox(height: AppSpacing.base),

                  CustomTextField(
                    controller: _subjectController,
                    label: 'Subject',
                    hintText: 'Order or product question',
                    onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                    validator: (v) => Validators.validateRequired(v, 'Subject'),
                  ),
                  const SizedBox(height: AppSpacing.base),

                  CustomTextField(
                    controller: _messageController,
                    label: 'Message',
                    hintText: 'How can we help?',
                    keyboardType: TextInputType.multiline,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    validator: (v) => Validators.validateRequired(v, 'Message'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),
            CustomButton(
              text: 'Send message',
              isLoading: _isSending,
              onPressed: _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Large contact tile. Only tappable when there is a real device action to run.
class _ContactTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String footnote;
  final VoidCallback? onTap;

  const _ContactTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.footnote,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isInteractive = onTap != null;

    final content = Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 23, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  footnote,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (isInteractive) ...[
            const SizedBox(width: AppSpacing.sm),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: AppColors.primary,
            ),
          ],
        ],
      ),
    );

    if (!isInteractive) return content;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        container: true,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  final String question;
  final String answer;

  const _FaqTile({required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(
          splashColor: AppColors.primary.withValues(alpha: 0.06),
          highlightColor: AppColors.primary.withValues(alpha: 0.04),
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base,
            vertical: 2,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            0,
            AppSpacing.base,
            AppSpacing.base,
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.primary,
          collapsedIconColor: AppColors.textMuted,
          title: Text(
            question,
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          children: [
            Text(
              answer,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
