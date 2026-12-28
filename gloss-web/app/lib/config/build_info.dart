/// Which build this is. `tool/web.sh` passes both values: the version of
/// `pubspec.yaml` and the short name of the commit. A program that was compiled
/// by hand has neither.
library;

const String huiBuildVersion = String.fromEnvironment('GLOSS_VERSION');

const String huiBuildCommit = String.fromEnvironment(
  'GLOSS_COMMIT',
  defaultValue: 'local',
);
