import 'package:almanac/cloud/firebase_bootstrap.dart';
import 'package:almanac/cloud/firebase_project_config.dart';
import 'package:almanac/cloud/firebase_project_store.dart';
import 'package:almanac/cloud/space_cloud_select.dart';
import 'package:almanac/cloud/space_invite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
  });

  tearDown(() {
    resetFirebaseBootstrapForTest(store: MemoryFirebaseProjectStore());
  });

  test('web native init accepts only a web app id', () {
    expect(
      firebaseNativeInitAllowed(appId: '1:1:android:abc', web: true),
      isFalse,
    );
    expect(firebaseNativeInitAllowed(appId: '1:1:web:abc', web: true), isTrue);
    expect(
      firebaseNativeInitAllowed(appId: '1:1:android:abc', web: false),
      isTrue,
    );
  });

  test('parses JS firebaseConfig from the console', () {
    const snippet = '''
const firebaseConfig = {
  apiKey: "AIzaJs",
  authDomain: "demo.firebaseapp.com",
  projectId: "demo-project",
  storageBucket: "demo.appspot.com",
  messagingSenderId: "123",
  appId: "1:123:web:abc"
};
''';
    final parsed = FirebaseProjectConfig.tryParse(snippet);
    expect(parsed?.apiKey, 'AIzaJs');
    expect(parsed?.projectId, 'demo-project');
    expect(parsed?.authDomain, 'demo.firebaseapp.com');
  });

  test('store round-trip then load prefers storage', () async {
    final store = MemoryFirebaseProjectStore();
    const config = FirebaseProjectConfig(
      apiKey: 'stored-key',
      projectId: 'stored-project',
    );
    await store.write(config);
    final loaded = await loadFirebaseProjectConfig(
      store: store,
      environment: const FirebaseProjectConfig(apiKey: '', projectId: ''),
      readFile: (_) async => '{"apiKey":"file-key","projectId":"file-project"}',
    );
    expect(loaded?.apiKey, 'stored-key');
    expect(loaded?.projectId, 'stored-project');
  });

  test('apply after bootstrap attempted switches memory to rest', () async {
    await applyFirebaseProjectConfig(null);
    expect(isRemoteSpaceCloudReady(), isFalse);
    expect(
      selectSpaceCloudTransport(
        nativeReady: isFirebaseAppReady(),
        restConfigured: isFirebaseRestConfigured(),
      ),
      SpaceCloudTransport.memory,
    );

    await applyFirebaseProjectConfig(
      const FirebaseProjectConfig(
        apiKey: 'live-key',
        projectId: 'live-project',
      ),
    );
    expect(isFirebaseRestConfigured(), isTrue);
    expect(isRemoteSpaceCloudReady(), isTrue);
    expect(
      selectSpaceCloudTransport(
        nativeReady: isFirebaseAppReady(),
        restConfigured: isFirebaseRestConfigured(),
      ),
      SpaceCloudTransport.rest,
    );
  });

  test('join without keys is refused when store is empty', () async {
    final result = await applyInviteProject(
      const SpaceInvite(code: 'home12abcd'),
    );
    expect(result, InviteProjectApply.missingKeys);
  });

  test('join saves keys from invite when local store is empty', () async {
    final result = await applyInviteProject(
      const SpaceInvite(
        code: 'home12abcd',
        apiKey: 'invite-key',
        projectId: 'invite-project',
      ),
    );
    expect(result, InviteProjectApply.applied);
    expect(currentFirebaseProjectConfig()?.projectId, 'invite-project');
  });

  test('join does not overwrite a different projectId', () async {
    await applyFirebaseProjectConfig(
      const FirebaseProjectConfig(apiKey: 'a', projectId: 'one'),
    );
    final result = await applyInviteProject(
      const SpaceInvite(code: 'home12abcd', apiKey: 'b', projectId: 'two'),
    );
    expect(result, InviteProjectApply.conflict);
    expect(currentFirebaseProjectConfig()?.projectId, 'one');
  });
}
