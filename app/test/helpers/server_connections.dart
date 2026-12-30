import 'package:vikunja_domain/vikunja_domain.dart';

ServerInfo _info({
  required String version,
  String motd = '',
  bool ldap = false,
  List<OpenIdProvider> openIdProviders = const [],
  Set<String> proFeatures = const {},
  List<String> backgroundProviders = const ['upload'],
  bool publicTeams = false,
  bool totp = true,
  bool demoMode = false,
  LegalLinks legal = const LegalLinks(),
  bool localAuth = true,
  bool registration = true,
  bool userDeletion = true,
  Uri? frontendUrl,
}) => ServerInfo(
  version: ServerVersion.tryParse(version),
  rawVersion: version,
  frontendUrl: frontendUrl,
  motd: motd,
  linkSharingEnabled: true,
  maxFileSize: '20MB',
  maxFileSizeBytes: 20 * 1024 * 1024,
  taskAttachmentsEnabled: true,
  enabledBackgroundProviders: backgroundProviders,
  totpEnabled: totp,
  legal: legal,
  caldavEnabled: true,
  auth: AuthMethods(
    localEnabled: localAuth,
    registrationEnabled: localAuth && registration,
    ldapEnabled: ldap,
    openIdConnectEnabled: openIdProviders.isNotEmpty,
    openIdProviders: openIdProviders,
  ),
  emailRemindersEnabled: true,
  userDeletionEnabled: userDeletion,
  taskCommentsEnabled: true,
  demoModeEnabled: demoMode,
  webhooksEnabled: true,
  publicTeamsEnabled: publicTeams,
  enabledProFeatures: proFeatures,
);

ServerConnection _connect(
  String root,
  ServerInfo info,
  Set<ApiVersion> apiVersions,
) => ServerConnection(
  rootUri: Uri.parse(root),
  apiVersions: apiVersions,
  info: info,
  capabilities: ServerCapabilities.derive(info: info, apiVersions: apiVersions),
);

ServerConnection legacyServer100({String root = 'https://old.example.com'}) =>
    _connect(root, _info(version: 'v1.0.0'), {ApiVersion.v1});

/// Older than 2.3.0, so it has no browser sign-in and is unsupported.
ServerConnection legacyServer200({
  String root = 'https://vikunja.example.com',
  List<OpenIdProvider> openIdProviders = const [],
}) => _connect(
  root,
  _info(version: 'v2.0.0', openIdProviders: openIdProviders),
  {ApiVersion.v1},
);

ServerConnection oauthServer230({
  String root = 'https://vikunja.example.com',
}) => _connect(root, _info(version: 'v2.3.0'), {ApiVersion.v1});

ServerConnection fullServer270({
  String root = 'https://tasks.example.org/vikunja',
  bool demoMode = false,
  bool userDeletion = true,
}) => _fullServer(
  root,
  version: 'v2.7.0',
  demoMode: demoMode,
  userDeletion: userDeletion,
);

/// [fullServer270] on 2.5.0, which cannot stop a follow through a parent
/// project for one task or subproject.
ServerConnection fullServer250({
  String root = 'https://tasks.example.org/vikunja',
}) => _fullServer(root, version: 'v2.5.0', demoMode: false, userDeletion: true);

/// [fullServer270] on 2.8.0, which has the trash.
ServerConnection fullServer280({
  String root = 'https://tasks.example.org/vikunja',
  bool demoMode = false,
  bool userDeletion = true,
  LegalLinks? legal,
}) => _fullServer(
  root,
  version: 'v2.8.0',
  demoMode: demoMode,
  userDeletion: userDeletion,
  legal: legal,
);

/// [fullServer270] on 2.9.1, where a project's move to another parent
/// removes the assignments of whoever loses access through it.
ServerConnection fullServer291({
  String root = 'https://tasks.example.org/vikunja',
}) => _fullServer(root, version: 'v2.9.1', demoMode: false, userDeletion: true);

/// Its legal links by default: the imprint, a privacy policy that is not a
/// web link, which the UI must not offer, and terms of service.
ServerConnection _fullServer(
  String root, {
  required String version,
  required bool demoMode,
  required bool userDeletion,
  LegalLinks? legal,
}) => _connect(
  root,
  _info(
    version: version,
    motd: 'Maintenance on Sunday from 02:00 to 03:00.',
    ldap: true,
    openIdProviders: const [
      OpenIdProvider(name: 'Keycloak', key: 'keycloak'),
      OpenIdProvider(name: 'Authentik', key: 'authentik'),
    ],
    proFeatures: const {'time_tracking', 'admin_panel'},
    backgroundProviders: const ['upload', 'unsplash'],
    publicTeams: true,
    demoMode: demoMode,
    userDeletion: userDeletion,
    legal:
        legal ??
        LegalLinks(
          imprintUrl: Uri.parse('https://example.org/imprint'),
          privacyPolicyUrl: Uri.parse('javascript:alert(1)'),
          links: [
            LegalLink(
              text: LegalLink.imprintText,
              url: Uri.parse('https://example.org/imprint'),
            ),
            LegalLink(
              text: LegalLink.privacyPolicyText,
              url: Uri.parse('javascript:alert(1)'),
            ),
            LegalLink(
              text: 'Terms of Service',
              url: Uri.parse('https://example.org/terms'),
            ),
          ],
        ),
  ),
  {ApiVersion.v1, ApiVersion.v2},
);

/// A 2.7 server with local accounts (single sign-on only without
/// [localAuth]), open [registration], invite links when [invites] and the
/// web at [frontendUrl] when given.
ServerConnection accountPagesServer270({
  String root = 'https://tasks.example.org/vikunja',
  bool localAuth = true,
  bool registration = true,
  bool invites = false,
  Uri? frontendUrl,
}) => _connect(
  root,
  _info(
    version: 'v2.7.0',
    localAuth: localAuth,
    registration: registration,
    frontendUrl: frontendUrl,
    proFeatures: {if (invites) 'user_invites'},
    openIdProviders: localAuth
        ? const []
        : const [OpenIdProvider(name: 'Keycloak', key: 'keycloak')],
  ),
  {ApiVersion.v1, ApiVersion.v2},
);

/// A 2.7 server whose /api/v2 is hidden, e.g. by a reverse proxy.
ServerConnection v1OnlyServer270({
  String root = 'https://vikunja.example.com',
}) => _connect(root, _info(version: 'v2.7.0'), {ApiVersion.v1});

/// [v1OnlyServer270] on 2.9.1.
ServerConnection v1OnlyServer291({
  String root = 'https://vikunja.example.com',
}) => _connect(root, _info(version: 'v2.9.1'), {ApiVersion.v1});

/// ADHdo 0.1.0 as its /info reports it: the issuer of its canonical https
/// public URL and coded refresh refusals. [issuer] defaults to [root].
ServerConnection adhdoServer010({
  String root = 'https://tasks.example.org',
  String? issuer,
  Uri? frontendUrl,
}) {
  final info = ServerInfo(
    version: ServerVersion.tryParse('0.1.0'),
    rawVersion: '0.1.0',
    frontendUrl: frontendUrl,
    auth: const AuthMethods(localEnabled: true),
    oauthIssuer: issuer ?? root,
    oauthRefreshCodedRefusals: true,
  );
  return _connect(root, info, {ApiVersion.v1, ApiVersion.v2});
}

ServerConnection unknownVersionServer({
  String root = 'https://fork.example.com',
  String version = 'custom-2024',
  bool v2 = false,
}) => _connect(root, _info(version: version), {
  ApiVersion.v1,
  if (v2) ApiVersion.v2,
});

/// An ADHdo server whose /info reports `task_support_profile_version`
/// [profileVersion] and, unless [mergePatch] is false,
/// `user_settings_merge_patch`.
ServerConnection taskSupportServer({
  String root = 'https://tasks.example.org/vikunja',
  int? profileVersion = 1,
  bool mergePatch = true,
  Set<ApiVersion> apiVersions = const {ApiVersion.v1, ApiVersion.v2},
}) => _connect(
  root,
  ServerInfo(
    version: ServerVersion.tryParse('0.1.0'),
    rawVersion: '0.1.0',
    userSettingsMergePatch: mergePatch,
    taskSupportProfileVersion: profileVersion,
    totpEnabled: true,
    caldavEnabled: true,
    auth: const AuthMethods(localEnabled: true),
  ),
  apiVersions,
);

/// An ADHdo server whose /info reports `task_plan_version` [planVersion].
ServerConnection taskPlanServer({
  String root = 'https://tasks.example.org/vikunja',
  int? planVersion = 1,
  Set<ApiVersion> apiVersions = const {ApiVersion.v1, ApiVersion.v2},
}) => _connect(
  root,
  ServerInfo(
    version: ServerVersion.tryParse('0.1.0'),
    rawVersion: '0.1.0',
    userSettingsMergePatch: true,
    taskSupportProfileVersion: 1,
    taskPlanVersion: planVersion,
    auth: const AuthMethods(localEnabled: true),
  ),
  apiVersions,
);

ServerConnection insecureServer({String root = 'http://192.168.1.20:3456'}) =>
    _connect(root, _info(version: 'v2.4.0'), {ApiVersion.v1, ApiVersion.v2});
