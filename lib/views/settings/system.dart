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
          title: localizations.softwareUpdate,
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
        title: localizations.github,
        enabled: true,
        contentPadding: EdgeInsets.zero,
        onTap: () =>
            unawaited(_openExternalLink(_SettingsViewState._githubUri)),
      ),
      const SizedBox(height: AppLayoutTokens.settingsOptionGap),
      _settingsActionCard(
        tokens: tokens,
        context: context,
        feedbackId: 'about-feedback-suggestions',
        title: localizations.feedbackSuggestions,
        enabled: true,
        contentPadding: EdgeInsets.zero,
        onTap: () =>
            unawaited(_openExternalLink(_SettingsViewState._issuesUri)),
      ),
    ];
  }

  Future<void> _openExternalLink(Uri uri) async {
    await widget.externalUrlLauncher(uri);
  }
}
