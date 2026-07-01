import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../utils/constants.dart';
import '../../../widgets/resort_logo.dart';
import 'admin_settings_menu.dart';

/// Shared layout pieces for the admin console — original web dashboard sizing.
class AdminLayout {
  static const maxContentWidth = 1320.0;
  static const pagePaddingDesktop = 40.0;
  static const pagePaddingTablet = 28.0;
  static const pagePaddingMobile = 16.0;
  static const panelRadius = 12.0;
  static const statPinkBg = Color(0xFFFFF0F4);
  static const greenTitle = Color(0xFF2E7D32);
  static const lightGreenBorder = Color(0xFFC8E6C9);
  static const mintCardBg = Color(0xFFF5F9F0);
  static const mintCardBorder = Color(0xFFD4E2D4);
}

class AdminTopNav extends StatefulWidget {
  const AdminTopNav({
    super.key,
    required this.items,
    required this.activeIndex,
    required this.onSelected,
    this.settingsIndex,
  });

  final List<String> items;
  final int activeIndex;
  final ValueChanged<int> onSelected;
  final int? settingsIndex;

  @override
  State<AdminTopNav> createState() => _AdminTopNavState();
}

class _AdminTopNavState extends State<AdminTopNav> {
  final _settingsKey = GlobalKey();

  int get _settingsIndex => widget.settingsIndex ?? widget.items.length - 1;

  void _openSettingsMenu() {
    final box = _settingsKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    AdminSettingsMenu.show(context, box);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pink,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: Row(
            children: [
              const ResortLogo(height: 42, tintWhite: true),
              const SizedBox(width: 12),
              Text(
                'Elenest Event Center',
                style: GoogleFonts.greatVibes(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1.1,
                ),
              ),
              const Spacer(),
              Expanded(
                flex: 4,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < widget.items.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        if (i == _settingsIndex)
                          AdminNavLink(
                            key: _settingsKey,
                            label: widget.items[i],
                            selected: false,
                            onTap: _openSettingsMenu,
                          )
                        else
                          AdminNavLink(
                            label: widget.items[i],
                            selected: i == widget.activeIndex,
                            onTap: () => widget.onSelected(i),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminNavLink extends StatelessWidget {
  const AdminNavLink({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            color: selected ? AppColors.pink : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class AdminPanel extends StatelessWidget {
  const AdminPanel({
    required this.child,
    this.borderColor,
    this.padding,
  });

  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.fromLTRB(28, 28, 28, 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AdminLayout.panelRadius),
        border: Border.all(
          color: borderColor ?? AdminLayout.lightGreenBorder,
          width: 1.5,
        ),
      ),
      child: child,
    );
  }
}

class AdminPageTitle extends StatelessWidget {
  const AdminPageTitle({
    required this.title,
    this.subtitle,
    this.center = false,
  });

  final String title;
  final String? subtitle;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ],
    );
  }
}

class AdminSectionTitle extends StatelessWidget {
  const AdminSectionTitle({
    required this.title,
    this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AdminLayout.greenTitle,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ],
    );
  }
}

class AdminPinkButton extends StatelessWidget {
  const AdminPinkButton({
    required this.label,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.5),
        minimumSize: Size(compact ? 0 : 88, compact ? 32 : 36),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 18,
          vertical: compact ? 6 : 10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 6 : 999),
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: compact ? 12 : 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AdminStatusBadge extends StatelessWidget {
  const AdminStatusBadge({
    required this.label,
    required this.background,
    required this.foreground,
    this.border,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: foreground,
        ),
      ),
    );
  }
}

class AdminDetailRow extends StatelessWidget {
  const AdminDetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdminPlaceholderPanel extends StatelessWidget {
  const AdminPlaceholderPanel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageTitle(title: title),
          const SizedBox(height: 24),
          Text(
            'This module is available in the admin console layout. Connect backend data when ready.',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}
