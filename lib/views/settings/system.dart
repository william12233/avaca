part of '../settings_view.dart';

extension _SystemSettings on _SettingsViewState {
  Widget _buildSystemAndAboutSettings(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'system-software-update',
          icon: Icons.system_update_alt_outlined,
          title: localizations.softwareUpdate,
          helpText: localizations.softwareUpdateDescription,
          minVerticalPadding: 0,
          child: SoftwareUpdateView(
            controller: updateController,
            shrinkWrap: true,
          ),
        ),
        const SizedBox(height: AppLayoutTokens.settingsOptionGap),
        _settingsExpansionCard(
          tokens: tokens,
          context: context,
          feedbackId: 'system-about',
          icon: Icons.info_outline,
          title: localizations.about,
          child: _buildAboutSettingsEmbedded(context, tokens),
        ),
      ],
    );
  }

  Widget _buildAboutSettingsEmbedded(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    return Column(children: _aboutSettingsChildren(context, tokens));
  }

  List<Widget> _aboutSettingsChildren(
    BuildContext context,
    AppLayoutTokens tokens,
  ) {
    final localizations = AppLocalizations.of(context);
    return [
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'about-github',
        icon: Icons.code_outlined,
        title: localizations.github,
        enabled: true,
        trailing: const Icon(Icons.open_in_new),
        onTap: () =>
            unawaited(_openExternalLink(_SettingsViewState._githubUri)),
      ),
      const SizedBox(height: AppLayoutTokens.settingsOptionGap),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'about-feedback-suggestions',
        icon: Icons.feedback_outlined,
        title: localizations.feedbackSuggestions,
        enabled: true,
        trailing: const Icon(Icons.open_in_new),
        onTap: () =>
            unawaited(_openExternalLink(_SettingsViewState._issuesUri)),
      ),
    ];
  }

  Future<void> _openExternalLink(Uri uri) async {
    await widget.externalUrlLauncher(uri);
  }
}
