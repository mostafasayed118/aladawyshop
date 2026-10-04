part of '../pages/catalog_page.dart';

/// T3: inline feedback under the search field. Idle shrinks to nothing so
/// the layout matches the pre-voice page exactly; denied explains WHY and
/// offers the OS settings hop (the only way out of a denied mic).
class _VoiceSearchStrip extends StatelessWidget {
  const _VoiceSearchStrip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;
    return BlocBuilder<VoiceSearchCubit, VoiceSearchState>(
      builder: (context, vs) => switch (vs.status) {
        VoiceSearchStatus.idle => const SizedBox.shrink(),
        VoiceSearchStatus.listening => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.graphic_eq_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchListening,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
        VoiceSearchStatus.denied => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.mic_off_rounded, size: 18, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchDenied,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              TextButton(
                onPressed: AppSettings.openAppSettings,
                child: Text(str.voiceSearchOpenSettings),
              ),
            ],
          ),
        ),
        VoiceSearchStatus.error => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  str.voiceSearchError,
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}
