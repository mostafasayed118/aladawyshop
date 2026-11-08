/// Shared UI kit for Adawy apps.
///
/// Forked from the frozen demo, then diverged: responsive helpers
/// (`src/responsive/`), content-width cap, SectionHeader flex fix,
/// dark-mode glass rules. The demo copy is untouched; this barrel is the
/// monorepo source of truth (see monorepo README "Known divergences").
/// Theme (colorScheme-driven), tokens, GlassCard, AdawyAppBar, SectionHeader.
library;

export 'src/haptics/adawy_haptics.dart';
export 'src/loading/adawy_skeleton.dart';
export 'src/media/adawy_product_image.dart';
export 'src/preview/adawy_preview.dart';
export 'src/privacy/privacy_page.dart';
export 'src/responsive/adawy_grid.dart';
export 'src/responsive/app_breakpoints.dart';
export 'src/responsive/responsive_layout_builder.dart';
export 'src/responsive/responsive_two_pane.dart';
export 'src/routing/adawy_onboarding_gate.dart';
export 'src/routing/push_transition.dart';
export 'src/feedback/app_toast.dart';
export 'src/util/clipboard_copy.dart';
export 'src/visibility/active_branch_scope.dart';
export 'theme/app_colors.dart';
export 'theme/app_theme.dart';
export 'theme/app_tokens.dart';
export 'widgets/adawy_admin_detail_row.dart';
export 'widgets/adawy_app_shell.dart';
export 'widgets/adawy_bottom_nav.dart';
export 'widgets/adawy_busy_indicator.dart';
export 'widgets/adawy_catalog_page_shell.dart';
export 'widgets/adawy_catalog_product_card.dart';
export 'widgets/adawy_catalog_shell.dart';
export 'widgets/adawy_coach_mark.dart';
export 'widgets/adawy_coupon_field.dart';
export 'widgets/adawy_count_up_grid.dart';
export 'widgets/adawy_empty_state.dart';
export 'widgets/adawy_error_retry_row.dart';
export 'widgets/adawy_laminate_exploder.dart';
export 'widgets/adawy_loading_view.dart';
export 'widgets/adawy_logo.dart';
export 'widgets/adawy_marquee.dart';
export 'widgets/adawy_nav_badge.dart';
export 'widgets/adawy_notifications_bell.dart';
export 'widgets/adawy_notifications_list.dart';
export 'widgets/adawy_not_found.dart';
export 'widgets/adawy_onboarding_page.dart';
export 'widgets/adawy_option_card_grid.dart';
export 'widgets/adawy_pill.dart';
export 'widgets/adawy_scaffold.dart';
export 'widgets/adawy_spec_card.dart';
export 'widgets/adawy_spec_panel.dart';
export 'widgets/adawy_status_view.dart';
export 'widgets/adawy_submit_success_view.dart';
export 'widgets/adawy_summary_rows.dart';
export 'widgets/adawy_summary_sheet.dart';
export 'widgets/admin_login_form_view.dart';
export 'widgets/admin_quote_details_view.dart';
export 'widgets/admin_quotes_list_view.dart';
export 'widgets/glass_card.dart';
export 'widgets/price_tiers_card.dart';
export 'widgets/section_header.dart';
