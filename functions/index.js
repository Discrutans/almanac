const { onDocumentWritten, onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

async function tokensForSpace(spaceId, exceptUid) {
  const members = await getFirestore()
    .collection("spaces")
    .doc(spaceId)
    .collection("members")
    .get();
  const tokens = [];
  for (const doc of members.docs) {
    if (exceptUid && doc.id === exceptUid) continue;
    const token = doc.get("fcmToken");
    if (typeof token === "string" && token.length > 0) tokens.push(token);
  }
  return tokens;
}

async function send(tokens, title, body, data) {
  if (!tokens.length) return;
  await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
    android: { priority: "high" },
    apns: { payload: { aps: { sound: "default" } } },
  });
}

exports.onSpaceEventWrite = onDocumentWritten(
  "spaces/{spaceId}/events/{eventId}",
  async (event) => {
    const before = event.data.before;
    const after = event.data.after;
    if (!after.exists) return;
    if (before.exists) return;
    const data = after.data() || {};
    const payload = data.payload || {};
    if (payload.isUndated === true) return;
    const title = data.title || "Almanac";
    const spaceId = event.params.spaceId;
    const authorId = data.authorId || "";
    const tokens = await tokensForSpace(spaceId, authorId);
    // Booking: owner is notified via onSpaceRequestCreate.
    if (payload.entrySource === "booking") {
      const space = await getFirestore().collection("spaces").doc(spaceId).get();
      const ownerId = space.get("ownerId");
      const filtered = [];
      const members = await space.ref.collection("members").get();
      for (const doc of members.docs) {
        if (doc.id === authorId || doc.id === ownerId) continue;
        const token = doc.get("fcmToken");
        if (typeof token === "string" && token.length > 0) filtered.push(token);
      }
      await send(filtered, title, title, {
        eventId: event.params.eventId,
        spaceId,
      });
      return;
    }
    await send(tokens, title, title, {
      eventId: event.params.eventId,
      spaceId,
    });
  },
);

exports.onSpaceRequestCreate = onDocumentCreated(
  "spaces/{spaceId}/requests/{requestId}",
  async (event) => {
    const data = event.data?.data() || {};
    const spaceId = event.params.spaceId;
    const space = await getFirestore().collection("spaces").doc(spaceId).get();
    const ownerId = space.get("ownerId");
    if (!ownerId) return;
    const owner = await space.ref.collection("members").doc(ownerId).get();
    const token = owner.get("fcmToken");
    const fields = data.fields || {};
    const name =
      fields.name || fields.displayName || fields["имя"] || "Almanac";
    await send(
      typeof token === "string" && token ? [token] : [],
      String(name),
      "booking",
      {
        eventId: `event-from-session-${event.params.requestId}`,
        spaceId,
      },
    );
  },
);
