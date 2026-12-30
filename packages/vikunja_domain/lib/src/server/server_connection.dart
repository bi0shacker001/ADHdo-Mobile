import 'package:meta/meta.dart';
import 'package:vikunja_domain/src/server/api_version.dart';
import 'package:vikunja_domain/src/server/capability.dart';
import 'package:vikunja_domain/src/server/server_capabilities.dart';
import 'package:vikunja_domain/src/server/server_info.dart';

@immutable
final class ServerConnection {
  const new({
    required this.rootUri,
    required this.apiVersions,
    required this.info,
    required this.capabilities,
  });

  /// Scheme, host, optional port and optional sub-path, without a trailing
  /// slash and without `/api/vN`, e.g. `https://example.com/vikunja`.
  final Uri rootUri;

  /// The API versions whose `/info` answered. Always contains [ApiVersion.v1]
  /// or [ApiVersion.v2], usually both on 2.4+.
  final Set<ApiVersion> apiVersions;
  final ServerInfo info;
  final ServerCapabilities capabilities;

  bool get isInsecure => rootUri.scheme == 'http';

  /// Every 2.4.0+ server serves `/api/v2`, so its absence on such a server
  /// means something in front of it (usually a reverse proxy) blocks it.
  bool get apiV2Missing =>
      !apiVersions.contains(ApiVersion.v2) &&
      (info.version?.isAtLeast(2, 4) ?? false);

  /// The by-index route is part of `/api/v2`. A fork may report its own
  /// release numbering (such as ADHdo), so the reachable v2 endpoint is
  /// stronger evidence than its release version. For v1-only servers retain
  /// the older version-based fallback.
  bool get hasTaskByIndexRoute =>
      apiVersions.contains(ApiVersion.v2) ||
      (info.version?.isAtLeast(2, 4) ?? true);

  ApiVersion get preferredApiVersion =>
      apiVersions.contains(ApiVersion.v2) ? ApiVersion.v2 : ApiVersion.v1;

  /// Whether the ADHdo Home profile can be edited: `/api/v2`, the
  /// merge-patch the server advertises and its own profile version 1,
  /// all three; there is no full-replace fallback for it.
  bool get supportsTaskSupportProfile =>
      preferredApiVersion == ApiVersion.v2 &&
      info.taskSupportProfileVersion == 1 &&
      info.userSettingsMergePatch &&
      capabilities.has(Capability.userSettingsMergePatch) &&
      capabilities.has(Capability.taskSupportProfile);

  /// Whether the server-selected task plan can be read: `/api/v2` and its
  /// own plan version 1, exactly.
  bool get supportsTaskPlan =>
      preferredApiVersion == ApiVersion.v2 &&
      info.taskPlanVersion == 1 &&
      capabilities.has(Capability.taskPlan);

  Uri apiBaseUri(ApiVersion version) =>
      rootUri.replace(path: '${rootUri.path}/api/${version.pathSegment}');
}
