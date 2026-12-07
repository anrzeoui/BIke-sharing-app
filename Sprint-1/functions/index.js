const {onCall, onRequest, HttpsError} = require('firebase-functions/v2/https');
const {defineSecret} = require('firebase-functions/params');
const admin = require('firebase-admin');
const Stripe = require('stripe');
const {billableMinutes, costForMinutes} = require('./pricing');

admin.initializeApp();
const db = admin.firestore();
const stripeKey = defineSecret('STRIPE_SECRET_KEY');
const webhookKey = defineSecret('STRIPE_WEBHOOK_SECRET');

function uidOf(request) {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Нэвтэрнэ үү.');
  return request.auth.uid;
}
function adminOf(request) {
  const uid = uidOf(request);
  if (request.auth.token.admin !== true) {
    throw new HttpsError('permission-denied', 'Зөвхөн оператор хийх үйлдэл.');
  }
  return uid;
}
function number(value, min, max, message) {
  if (typeof value !== 'number' || !Number.isFinite(value) || value < min || value > max) {
    throw new HttpsError('invalid-argument', message);
  }
  return value;
}
function id(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,80}$/.test(value)) {
    throw new HttpsError('invalid-argument', 'Буруу код.');
  }
  return value;
}

exports.startRental = onCall(async (request) => {
  const uid = uidOf(request);
  const bikeId = id(request.data.bikeId);
  const userRef = db.collection('users').doc(uid);
  const bikeRef = db.collection('bikes').doc(bikeId);
  const rentalRef = db.collection('rentals').doc();
  return db.runTransaction(async (tx) => {
    const [user, bike] = await Promise.all([tx.get(userRef), tx.get(bikeRef)]);
    if (!user.exists) throw new HttpsError('failed-precondition', 'Профайл үүсээгүй байна.');
    if (user.data().activeRentalId || user.data().unpaidRentalId) {
      throw new HttpsError('failed-precondition', 'Идэвхтэй эсвэл төлөөгүй түрээс байна.');
    }
    if (!bike.exists || bike.data().status !== 'available') {
      throw new HttpsError('failed-precondition', 'Дугуй сул биш байна.');
    }
    const stationId = bike.data().stationId;
    const stationRef = db.collection('stations').doc(stationId);
    const station = await tx.get(stationRef);
    if (!station.exists || station.data().availableCount < 1) {
      throw new HttpsError('failed-precondition', 'Зогсоолын мэдээлэл буруу байна.');
    }
    tx.update(bikeRef, {status: 'in_use', stationId: null});
    tx.update(stationRef, {availableCount: admin.firestore.FieldValue.increment(-1)});
    tx.update(userRef, {activeRentalId: rentalRef.id});
    tx.create(rentalRef, {userId: uid, bikeId, startStationId: stationId,
      startedAt: admin.firestore.FieldValue.serverTimestamp(), status: 'active'});
    return {rentalId: rentalRef.id};
  });
});

exports.finishRental = onCall(async (request) => {
  const uid = uidOf(request);
  const stationId = id(request.data.stationId);
  const userRef = db.collection('users').doc(uid);
  const stationRef = db.collection('stations').doc(stationId);
  return db.runTransaction(async (tx) => {
    const user = await tx.get(userRef);
    const rentalId = user.data()?.activeRentalId;
    if (!rentalId) throw new HttpsError('failed-precondition', 'Идэвхтэй түрээс алга.');
    const rentalRef = db.collection('rentals').doc(rentalId);
    const [rental, station] = await Promise.all([tx.get(rentalRef), tx.get(stationRef)]);
    if (!rental.exists || rental.data().userId !== uid || rental.data().status !== 'active') {
      throw new HttpsError('failed-precondition', 'Түрээсийн төлөв буруу байна.');
    }
    if (!station.exists || station.data().enabled !== true ||
        station.data().availableCount >= station.data().capacity) {
      throw new HttpsError('failed-precondition', 'Энэ зогсоолд буцаах боломжгүй.');
    }
    const bikeRef = db.collection('bikes').doc(rental.data().bikeId);
    const bike = await tx.get(bikeRef);
    if (!bike.exists || bike.data().status !== 'in_use') {
      throw new HttpsError('failed-precondition', 'Дугуйн төлөв буруу байна.');
    }
    const started = rental.data().startedAt?.toMillis();
    if (!started) throw new HttpsError('failed-precondition', 'Эхэлсэн цаг тодорхойгүй.');
    const minutes = billableMinutes(Math.max(0, Date.now() - started));
    const cents = costForMinutes(minutes);
    tx.update(bikeRef, {status: 'available', stationId});
    tx.update(stationRef, {availableCount: admin.firestore.FieldValue.increment(1)});
    tx.update(userRef, {activeRentalId: admin.firestore.FieldValue.delete(), unpaidRentalId: rentalId});
    tx.update(rentalRef, {status: 'payment_pending', endStationId: stationId,
      endedAt: admin.firestore.FieldValue.serverTimestamp(), minutes, amountCents: cents});
    return {rentalId, minutes, amountCents: cents};
  });
});

exports.createPayment = onCall({secrets: [stripeKey]}, async (request) => {
  const uid = uidOf(request);
  const rentalId = id(request.data.rentalId);
  const ref = db.collection('rentals').doc(rentalId);
  const rental = await ref.get();
  if (!rental.exists || rental.data().userId !== uid ||
      rental.data().status !== 'payment_pending') {
    throw new HttpsError('failed-precondition', 'Төлөх түрээс олдсонгүй.');
  }
  const stripe = new Stripe(stripeKey.value());
  const intent = await stripe.paymentIntents.create({amount: rental.data().amountCents,
    currency: 'usd', automatic_payment_methods: {enabled: true},
    metadata: {rentalId, userId: uid}}, {idempotencyKey: `rental-${rentalId}`});
  await ref.update({paymentIntentId: intent.id});
  return {clientSecret: intent.client_secret, amountCents: rental.data().amountCents};
});

exports.stripeWebhook = onRequest({secrets: [stripeKey, webhookKey]}, async (req, res) => {
  let event;
  try {
    event = new Stripe(stripeKey.value()).webhooks.constructEvent(
      req.rawBody, req.headers['stripe-signature'], webhookKey.value());
  } catch (_) { res.status(400).send('Invalid signature'); return; }
  if (event.type === 'payment_intent.succeeded') {
    const intent = event.data.object;
    const rentalId = intent.metadata?.rentalId;
    if (rentalId && /^[A-Za-z0-9_-]{1,80}$/.test(rentalId)) {
      const ref = db.collection('rentals').doc(rentalId);
      await db.runTransaction(async (tx) => {
        const rental = await tx.get(ref);
        if (rental.exists && rental.data().status === 'payment_pending' &&
            rental.data().paymentIntentId === intent.id &&
            rental.data().amountCents === intent.amount) {
          tx.update(ref, {status: 'paid', paidAt: admin.firestore.FieldValue.serverTimestamp()});
          const userRef = db.collection('users').doc(rental.data().userId);
          tx.update(userRef, {unpaidRentalId: admin.firestore.FieldValue.delete()});
        }
      });
    }
  }
  res.sendStatus(200);
});

// --- Sprint 3: operator endpoints (require the `admin` custom claim) -------

// available <-> maintenance. A bike being ridden cannot be changed; docked
// bikes keep the station's availableCount in step with their status.
exports.setBikeStatus = onCall(async (request) => {
  adminOf(request);
  const bikeId = id(request.data.bikeId);
  const status = request.data.status;
  if (status !== 'available' && status !== 'maintenance') {
    throw new HttpsError('invalid-argument', 'Төлөв буруу байна.');
  }
  const bikeRef = db.collection('bikes').doc(bikeId);
  return db.runTransaction(async (tx) => {
    const bike = await tx.get(bikeRef);
    if (!bike.exists) throw new HttpsError('not-found', 'Дугуй олдсонгүй.');
    const current = bike.data().status;
    if (current === 'in_use') {
      throw new HttpsError('failed-precondition', 'Дугуй ашиглагдаж байна.');
    }
    if (current === status) return {bikeId, status};
    const stationId = bike.data().stationId;
    if (stationId) {
      const stationRef = db.collection('stations').doc(stationId);
      const delta = status === 'available' ? 1 : -1;
      tx.update(stationRef, {availableCount: admin.firestore.FieldValue.increment(delta)});
    }
    tx.update(bikeRef, {status});
    return {bikeId, status};
  });
});

exports.addBike = onCall(async (request) => {
  adminOf(request);
  const bikeId = id(request.data.bikeId);
  const stationId = id(request.data.stationId);
  const bikeRef = db.collection('bikes').doc(bikeId);
  const stationRef = db.collection('stations').doc(stationId);
  return db.runTransaction(async (tx) => {
    const [bike, station] = await Promise.all([tx.get(bikeRef), tx.get(stationRef)]);
    if (bike.exists) throw new HttpsError('already-exists', 'Энэ кодтой дугуй бий.');
    if (!station.exists) throw new HttpsError('not-found', 'Зогсоол олдсонгүй.');
    // Docked bikes of any status take a dock; count them, not availableCount.
    const docked = await tx.get(db.collection('bikes').where('stationId', '==', stationId));
    if (docked.size >= station.data().capacity) {
      throw new HttpsError('failed-precondition', 'Зогсоол дүүрсэн байна.');
    }
    tx.create(bikeRef, {stationId, status: 'available'});
    tx.update(stationRef, {availableCount: admin.firestore.FieldValue.increment(1)});
    return {bikeId};
  });
});

// Creates a station or edits name, location, capacity and enabled flag.
// availableCount is owned by the rental/bike transactions and never set here.
exports.saveStation = onCall(async (request) => {
  adminOf(request);
  const d = request.data;
  const stationId = id(d.stationId);
  const name = typeof d.name === 'string' ? d.name.trim() : '';
  if (name.length < 2 || name.length > 60) {
    throw new HttpsError('invalid-argument', 'Нэр 2–60 тэмдэгт байна.');
  }
  const latitude = number(d.latitude, -90, 90, 'Өргөрөг буруу.');
  const longitude = number(d.longitude, -180, 180, 'Уртраг буруу.');
  const capacity = number(d.capacity, 1, 200, 'Багтаамж 1–200 байна.');
  if (!Number.isInteger(capacity)) throw new HttpsError('invalid-argument', 'Багтаамж бүхэл тоо.');
  if (typeof d.enabled !== 'boolean') throw new HttpsError('invalid-argument', 'enabled буруу.');
  const ref = db.collection('stations').doc(stationId);
  return db.runTransaction(async (tx) => {
    const station = await tx.get(ref);
    const fields = {name, capacity, enabled: d.enabled,
      location: new admin.firestore.GeoPoint(latitude, longitude)};
    if (station.exists) {
      const docked = await tx.get(db.collection('bikes').where('stationId', '==', stationId));
      if (capacity < docked.size) {
        throw new HttpsError('failed-precondition', `Одоо ${docked.size} дугуй байрлаж байна.`);
      }
      tx.update(ref, fields);
    } else {
      tx.create(ref, {...fields, availableCount: 0});
    }
    return {stationId};
  });
});
