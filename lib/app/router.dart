

/// Route paths, so screens do not scatter string literals.
abstract final class Routes {
  static const home = '/';
  static const history = '/history';
  static const insights = '/insights';
  static const profile = '/profile';

  /// The splash followed by the welcome pages.
  static const welcome = '/welcome';
  static const checkin = '/checkin';
  static const search = '/search';
  static const faces = '/debug/faces';

  static String day(String dayKey) => '/day/$dayKey';

  /// [entryId] attaches the answers to an existing check-in.
  static String reflection(String promptId, {String? entryId}) =>
      entryId == null
      ? '/reflection/$promptId'
      : '/reflection/$promptId?entry=$entryId';
}
