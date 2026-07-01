import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/utils/responsive.dart';
import '../../models/user_role.dart';
import '../../utils/constants.dart';
import '../../utils/feature_routes.dart';
import '../../widgets/resort_logo.dart';

/// Website-style auth shell — pink header, green banner, centered form card.
class WebsiteAuthLayout extends StatelessWidget {
  const WebsiteAuthLayout({
    super.key,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.cardTitle,
    required this.cardDescription,
    required this.form,
    this.footer,
  });

  final String bannerTitle;
  final String bannerSubtitle;
  final String cardTitle;
  final String cardDescription;
  final Widget form;
  final Widget? footer;

  static const _bannerGreen = Color(0xFFE8F5E9);
  static const _headingGreen = Color(0xFF2E7D32);
  static const _cardTint = Color(0xFFFFF8FA);
  static const _navItems = [
    'HOME',
    'ABOUT US',
    'REVIEWS',
    'FACILITIES',
    "FAQ'S",
    'ACTIVITIES',
    'CONTACT US',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _WebsiteTopBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 48),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AuthBanner(
                        title: bannerTitle,
                        subtitle: bannerSubtitle,
                      ),
                      const SizedBox(height: 28),
                      Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: _AuthCard(
                            title: cardTitle,
                            description: cardDescription,
                            form: form,
                            footer: footer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WebsiteTopBar extends StatelessWidget {
  const _WebsiteTopBar();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pink,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          child: Row(
            children: [
              const ResortLogo(height: 36, tintWhite: true),
              const SizedBox(width: 10),
              Text(
                'Elenest Event Center',
                style: GoogleFonts.greatVibes(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1.1,
                ),
              ),
              const Spacer(),
              if (!context.isMobile)
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        for (var i = 0; i < WebsiteAuthLayout._navItems.length; i++) ...[
                          if (i > 0) const SizedBox(width: 14),
                          _NavLink(label: WebsiteAuthLayout._navItems[i]),
                        ],
                        const SizedBox(width: 16),
                        _BookNowButton(),
                        const SizedBox(width: 10),
                        _ProfileButton(),
                      ],
                    ),
                  ),
                )
              else ...[
                _BookNowButton(compact: true),
                const SizedBox(width: 8),
                _ProfileButton(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({required this.label});

  final String label;

  void _onTap(BuildContext context) {
    if (label == 'HOME') {
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoleRoutes.landing,
        (route) => false,
      );
      return;
    }

    final title = label == "FAQ'S"
        ? "FAQ's"
        : label[0] + label.substring(1).toLowerCase();

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FeatureRoutes.screenFor(title)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _onTap(context),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _BookNowButton extends StatelessWidget {
  const _BookNowButton({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoleRoutes.customerLogin),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 18,
            vertical: compact ? 8 : 10,
          ),
          child: Text(
            'BOOK NOW',
            style: GoogleFonts.poppins(
              color: AppColors.pink,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.2),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoleRoutes.adminLogin),
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.person_outline, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _AuthBanner extends StatelessWidget {
  const _AuthBanner({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 28),
      decoration: BoxDecoration(
        color: WebsiteAuthLayout._bannerGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              color: WebsiteAuthLayout._headingGreen,
              fontSize: 32,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              color: Colors.grey.shade700,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.title,
    required this.description,
    required this.form,
    this.footer,
  });

  final String title;
  final String description;
  final Widget form;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(36, 36, 36, 32),
          decoration: BoxDecoration(
            color: WebsiteAuthLayout._cardTint,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.pink.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: GoogleFonts.playfairDisplay(
                  color: WebsiteAuthLayout._headingGreen,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: GoogleFonts.poppins(
                  color: Colors.grey.shade700,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              form,
              if (footer != null) ...[
                const SizedBox(height: 18),
                footer!,
              ],
            ],
          ),
        ),
        const Positioned(
          top: 12,
          right: 12,
          child: _FlowerAccent(),
        ),
        const Positioned(
          bottom: 12,
          left: 12,
          child: _FlowerAccent(size: 18),
        ),
      ],
    );
  }
}

class _FlowerAccent extends StatelessWidget {
  const _FlowerAccent({this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.local_florist,
      size: size,
      color: AppColors.pink.withValues(alpha: 0.35),
    );
  }
}

/// Website-style labeled text field with pink focus border.
class WebsiteAuthField extends StatelessWidget {
  const WebsiteAuthField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.suffixIcon,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade800,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          validator: validator,
          style: GoogleFonts.poppins(fontSize: 14),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            filled: true,
            fillColor: Colors.white,
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppColors.pink, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.red.shade400),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pink primary action button used on website auth cards.
class WebsiteAuthButton extends StatelessWidget {
  const WebsiteAuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.pink,
          disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Text(
                label,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
      ),
    );
  }
}

/// Footer link row: plain text + tappable pink link.
class WebsiteAuthFooterLink extends StatelessWidget {
  const WebsiteAuthFooterLink({
    super.key,
    required this.prefix,
    required this.linkLabel,
    required this.onTap,
  });

  final String prefix;
  final String linkLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          prefix,
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            linkLabel,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.pink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
