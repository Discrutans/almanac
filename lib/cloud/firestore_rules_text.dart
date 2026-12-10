/// Правила для вставки в Console. Телефон не читает firebase/firestore.rules.
/// Должны совпадать с firebase/firestore.rules (см. test/cloud/firestore_rules_test.dart).
const firestoreRulesText = r'''rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function signedIn() {
      return request.auth != null;
    }

    function isMember(spaceId) {
      return signedIn() &&
        exists(/databases/$(database)/documents/spaces/$(spaceId)/members/$(request.auth.uid));
    }

    function isOwner(spaceId) {
      return isMember(spaceId) &&
        get(/databases/$(database)/documents/spaces/$(spaceId)/members/$(request.auth.uid)).data.role == 'owner';
    }

    function isSelfMember(memberId) {
      return signedIn() && request.auth.uid == memberId;
    }

    function spaceOf(spaceId) {
      return get(/databases/$(database)/documents/spaces/$(spaceId)).data;
    }

    // Владелец после текущего коммита. Нужен, когда пространство создаётся в том же batch.
    function ownsSpaceAfter(spaceId) {
      return signedIn() &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)).data.ownerId == request.auth.uid &&
        existsAfter(/databases/$(database)/documents/spaces/$(spaceId)/members/$(request.auth.uid)) &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/members/$(request.auth.uid)).data.role == 'owner';
    }

    function membersCanWriteEvents(spaceId) {
      return isOwner(spaceId) || (
        isMember(spaceId) &&
        spaceOf(spaceId).kind == 'collaborative' &&
        spaceOf(spaceId).membersViewOnly != true
      );
    }

    function isOwnBookingEventCreate(spaceId) {
      return isMember(spaceId) &&
        spaceOf(spaceId).bookingOpen == true &&
        request.resource.data.authorId == request.auth.uid &&
        request.resource.data.payload.entrySource == 'booking' &&
        request.resource.data.payload.requestId is string &&
        existsAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.payload.requestId)) &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.payload.requestId)).data.memberId
          == request.auth.uid;
    }

    function slotLockMatchesOwnRequest(spaceId) {
      return request.resource.data.requestId is string &&
        request.resource.data.serviceId is string &&
        existsAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.requestId)) &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.requestId)).data.memberId
          == request.auth.uid &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.requestId)).data.serviceId
          == request.resource.data.serviceId &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.requestId)).data.start
          == request.resource.data.start &&
        getAfter(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(request.resource.data.requestId)).data.end
          == request.resource.data.end;
    }

    function keepsMemberRole() {
      return request.resource.data.role == resource.data.role;
    }

    function selfMemberTokenOnly() {
      return keepsMemberRole() &&
        request.resource.data.diff(resource.data).affectedKeys().hasOnly(['fcmToken']);
    }

    // Лимит 3 совпадает с freeSpaceMemberCap в lib/cloud/cloud_features.dart.
    function inviteJoinBump(code) {
      return signedIn() &&
        request.resource.data.diff(resource.data).affectedKeys().hasOnly(['memberCount']) &&
        request.resource.data.memberCount == resource.data.memberCount + 1 &&
        (
          resource.data.rosterOpen == true ||
          resource.data.memberCount < 3
        ) &&
        existsAfter(/databases/$(database)/documents/spaces/$(resource.data.spaceId)/members/$(request.auth.uid)) &&
        getAfter(/databases/$(database)/documents/spaces/$(resource.data.spaceId)/members/$(request.auth.uid)).data.role == 'member' &&
        getAfter(/databases/$(database)/documents/spaces/$(resource.data.spaceId)/members/$(request.auth.uid)).data.inviteCode == code;
    }

    function memberInviteAccepted(spaceId) {
      let code = request.resource.data.inviteCode;
      return request.resource.data.role == 'member' &&
        code is string &&
        exists(/databases/$(database)/documents/invites/$(code)) &&
        existsAfter(/databases/$(database)/documents/invites/$(code)) &&
        get(/databases/$(database)/documents/invites/$(code)).data.spaceId == spaceId &&
        getAfter(/databases/$(database)/documents/invites/$(code)).data.memberCount ==
          get(/databases/$(database)/documents/invites/$(code)).data.memberCount + 1 &&
        (
          get(/databases/$(database)/documents/invites/$(code)).data.rosterOpen == true ||
          get(/databases/$(database)/documents/invites/$(code)).data.memberCount < 3
        );
    }

    match /invites/{code} {
      allow get: if signedIn();
      allow list: if false;
      allow create: if ownsSpaceAfter(request.resource.data.spaceId) &&
        !exists(/databases/$(database)/documents/spaces/$(request.resource.data.spaceId)) &&
        request.resource.data.memberCount == 1;
      allow update: if isOwner(resource.data.spaceId) || inviteJoinBump(code);
      allow delete: if isOwner(resource.data.spaceId);
    }

    match /planInvites/{token} {
      allow get: if signedIn();
      allow list: if false;
      allow create: if ownsSpaceAfter(request.resource.data.spaceId);
      allow update, delete: if isOwner(resource.data.spaceId);
      match /votes/{voteId} {
        allow read, create: if signedIn();
      }
    }

    match /ownerBilling/{uid} {
      allow read: if signedIn() && request.auth.uid == uid;
      allow write: if false;
    }

    match /{path=**}/members/{memberId} {
      allow read: if isSelfMember(memberId);
      allow update: if isSelfMember(memberId) && selfMemberTokenOnly();
    }

    match /spaces/{spaceId} {
      allow get: if isMember(spaceId);
      allow list: if isMember(spaceId);
      allow create: if signedIn() && request.resource.data.ownerId == request.auth.uid;
      allow update, delete: if isOwner(spaceId);

      match /members/{memberId} {
        allow read: if isMember(spaceId);
        allow create: if isSelfMember(memberId) && (
          (
            request.resource.data.role == 'owner' &&
            getAfter(/databases/$(database)/documents/spaces/$(spaceId)).data.ownerId
              == request.auth.uid
          ) ||
          memberInviteAccepted(spaceId)
        );
        allow update: if isOwner(spaceId) ||
          (isSelfMember(memberId) && selfMemberTokenOnly());
        allow delete: if isOwner(spaceId) || isSelfMember(memberId);
      }

      match /events/{eventId} {
        allow read: if isMember(spaceId);
        allow create: if membersCanWriteEvents(spaceId) ||
          isOwnBookingEventCreate(spaceId);
        allow update: if membersCanWriteEvents(spaceId);
        allow delete: if membersCanWriteEvents(spaceId) || (
          isMember(spaceId) &&
          resource.data.authorId == request.auth.uid &&
          resource.data.payload.entrySource == 'booking'
        );
      }

      match /services/{id} {
        allow read: if isMember(spaceId);
        allow write: if isOwner(spaceId);
      }

      match /windows/{id} {
        allow read: if isMember(spaceId);
        allow write: if isOwner(spaceId);
      }

      match /requests/{id} {
        allow read: if isMember(spaceId);
        allow create: if isMember(spaceId) &&
          get(/databases/$(database)/documents/spaces/$(spaceId)).data.bookingOpen == true;
        allow update: if isOwner(spaceId) || (
          isMember(spaceId) &&
          resource.data.memberId == request.auth.uid &&
          request.resource.data.diff(resource.data).affectedKeys().hasOnly(['status']) &&
          request.resource.data.status != 'confirmed'
        );
      }

      match /plans/{planId} {
        allow read: if isMember(spaceId);
        allow create, delete: if isOwner(spaceId);
        allow update: if isOwner(spaceId);
        match /votes/{voteId} {
          allow read: if isMember(spaceId);
          allow create: if isMember(spaceId);
        }
      }

      match /slotLocks/{id} {
        allow read: if isMember(spaceId);
        allow create: if isMember(spaceId) && slotLockMatchesOwnRequest(spaceId);
        allow update: if isOwner(spaceId) || (
          isMember(spaceId) && slotLockMatchesOwnRequest(spaceId)
        );
        allow delete: if isOwner(spaceId) || (
          isMember(spaceId) &&
          exists(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(resource.data.requestId)) &&
          get(/databases/$(database)/documents/spaces/$(spaceId)/requests/$(resource.data.requestId)).data.memberId
            == request.auth.uid
        );
      }

      match /eventLocks/{eventId} {
        allow read: if isMember(spaceId);
        allow create: if membersCanWriteEvents(spaceId) &&
          request.resource.data.uid == request.auth.uid;
        allow update: if membersCanWriteEvents(spaceId) && (
          (
            resource.data.uid == request.auth.uid &&
            resource.data.deviceId == request.resource.data.deviceId
          ) ||
          resource.data.expiresAt <= request.time
        );
        allow delete: if isMember(spaceId) &&
          resource.data.expiresAt <= request.time;
      }
    }
  }
}
''';
