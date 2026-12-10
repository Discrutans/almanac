import 'dart:io';

import 'package:almanac/cloud/firestore_rules_text.dart';
import 'package:flutter_test/flutter_test.dart';

String _normalize(String source) => source.replaceAll('\r\n', '\n').trim();

void main() {
  final rules = _normalize(firestoreRulesText);

  test('dart rules match firebase/firestore.rules', () {
    final file = File('firebase/firestore.rules');
    expect(file.existsSync(), isTrue);
    expect(_normalize(file.readAsStringSync()), rules);
  });

  test('join uses the invite, not an open member list', () {
    expect(rules, contains('function memberInviteAccepted(spaceId)'));
    expect(rules, contains('function inviteJoinBump(code)'));
    expect(
      rules,
      contains(
        'match /members/{memberId} {\n        allow read: if isMember(spaceId);',
      ),
    );
    expect(rules, contains('allow get: if isMember(spaceId);'));
    expect(rules, isNot(contains('allow create: if signedIn();')));
    expect(
      rules,
      contains(
        'match /plans/{planId} {\n        allow read: if isMember(spaceId);',
      ),
    );
    expect(
      rules,
      contains(
        'match /votes/{voteId} {\n        allow read, create: if signedIn();',
      ),
    );
  });

  test('member cannot become owner on update or foreign create', () {
    expect(rules, contains('request.resource.data.role == resource.data.role'));
    expect(rules, contains('getAfter('));
    expect(rules, contains("request.resource.data.role == 'owner'"));
    expect(rules, contains("request.resource.data.role == 'member'"));
  });

  test('invite codes are get-only and planInvites writes need owner', () {
    expect(rules, contains('allow list: if false;'));
    expect(rules, isNot(contains('allow update: if signedIn();')));
    expect(rules, contains('ownsSpaceAfter(request.resource.data.spaceId)'));
    expect(
      rules,
      contains('allow update, delete: if isOwner(resource.data.spaceId);'),
    );
  });

  test('family members write events, booking members create slot events', () {
    expect(rules, contains("spaceOf(spaceId).kind == 'collaborative'"));
    expect(rules, contains('isOwnBookingEventCreate(spaceId)'));
    expect(rules, contains('slotLockMatchesOwnRequest(spaceId)'));
    expect(rules, contains('allow write: if false;'));
  });

  test('booking requests still require bookingOpen', () {
    expect(rules, contains('data.bookingOpen == true'));
    expect(rules, contains("resource.data.memberId == request.auth.uid"));
    expect(rules, contains("affectedKeys().hasOnly(['status'])"));
    expect(rules, contains('request.resource.data.status != \'confirmed\''));
    expect(rules, contains('match /slotLocks/{id}'));
    expect(rules, contains('match /plans/{planId}'));
    expect(rules, contains('match /planInvites/{token}'));
  });

  test('member self-update is fcmToken only on nested and collection group', () {
    expect(rules, contains('function selfMemberTokenOnly()'));
    expect(rules, contains("affectedKeys().hasOnly(['fcmToken'])"));
    expect(
      rules,
      contains(
        'allow update: if isSelfMember(memberId) && selfMemberTokenOnly();',
      ),
    );
    expect(
      rules,
      contains(
        'allow update: if isOwner(spaceId) ||\n          (isSelfMember(memberId) && selfMemberTokenOnly());',
      ),
    );
  });

  test('member self-rules take memberId and ownerBilling is uid-only', () {
    expect(rules, contains('function isSelfMember(memberId)'));
    expect(rules, contains('isSelfMember(memberId)'));
    expect(rules, isNot(contains('function isSelfMember()')));
    expect(rules, contains('match /ownerBilling/{uid}'));
    expect(
      rules,
      contains('allow read: if signedIn() && request.auth.uid == uid;'),
    );
    expect(
      rules,
      isNot(
        contains(
          'allow read, write: if signedIn() && request.auth.uid == uid;',
        ),
      ),
    );
  });

  test('eventLocks renew same device and delete only after expiry', () {
    expect(rules, contains('match /eventLocks/{eventId}'));
    expect(rules, contains('resource.data.expiresAt <= request.time'));
    expect(
      rules,
      contains('resource.data.deviceId == request.resource.data.deviceId'),
    );
    expect(
      rules,
      contains(
        'allow delete: if isMember(spaceId) &&\n          resource.data.expiresAt <= request.time;',
      ),
    );
  });
}
