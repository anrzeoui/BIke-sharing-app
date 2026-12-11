const {onCall, onRequest, HttpsError} = require('firebase-functions/v2/https');
const {setGlobalOptions} = require('firebase-functions/v2');
const {defineSecret} = require('firebase-functions/params');
const logger = require('firebase-functions/logger');
const admin = require('firebase-admin');
const {FieldValue, GeoPoint} = require('firebase-admin/firestore');
const Stripe = require('stripe');
const {billableMinutes, costForMinutes} = require('./pricing');
const {isId, isNumberIn, cleanName, hasFreeDock, canReuseIntent} = require('./validation');

// Caps the instance count so a traffic spike or abuse cannot run up the bill.
setGlobalOptions({maxInstances: 10});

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
  if (!isNumberIn(value, min, max)) throw new HttpsError('invalid-argument', message);
  return value;
}
function id(value) {
  if (!isId(value)) throw new HttpsError('invalid-argument', 'Буруу код.');
  return value;
}
function dataOf(request) {
  const data = request.data;
  if (!data || typeof data !== 'object') throw new HttpsError('invalid-argument', 'Өгөгдөл буруу.');
  return data;
}
// Bikes parked at a station, whatever their status, read inside [tx].
async function dockedCount(tx, stationId) {
  const docked = await tx.get(db.collection('bikes').where('stationId', '==', stationId));
  return docked.size;
}

exports.startRental = onCall(async (request) => {
  const uid = uidOf(request);
  const bikeId = id(dataOf(request).bikeId);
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
    if (!isId(stationId)) throw new HttpsError('failed-precondition', 'Дугуй зогсоолд байхгүй.');
    const stationRef = db.collection('stations').doc(stationId);
    const station = await tx.get(stationRef);
    if (!station.exists || station.data().availableCount < 1) {
      throw new HttpsError('failed-precondition', 'Зогсоолын мэдээлэл буруу байна.');
    }
    tx.update(bikeRef, {status: 'in_use', stationId: null});
    tx.update(stationRef, {availableCount: FieldValue.increment(-1)});
    tx.update(userRef, {activeRentalId: rentalRef.id});
    tx.create(rentalRef, {userId: uid, bikeId, startStationId: stationId,
      startedAt: FieldValue.serverTimestamp(), status: 'active'});
    return {rentalId: rentalRef.id};
  });
});

exports.finishRental = onCall(async (request) => {
  const uid = uidOf(request);
  const stationId = id(dataOf(request).stationId);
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
    const bikeRef = db.collection('bikes').doc(rental.data().bikeId);
    const [bike, docked] = await Promise.all([tx.get(bikeRef), dockedCount(tx, stationId)]);
    if (!station.exists || !hasFreeDock(station.data(), docked)) {
      throw new HttpsError('failed-precondition', 'Энэ зогсоолд сул зогсоол алга.');
    }
    if (!bike.exists || bike.data().status !== 'in_use') {
      throw new HttpsError('failed-precondition', 'Дугуйн төлөв буруу байна.');
    }
    const started = rental.data().startedAt?.toMillis();
    if (!started) throw new HttpsError('failed-precondition', 'Эхэлсэн цаг тодорхойгүй.');
    const minutes = billableMinutes(Math.max(0, Date.now() - started));
    const cents = costForMinutes(minutes);
    tx.update(bikeRef, {status: 'available', stationId});
    tx.update(stationRef, {availableCount: FieldValue.increment(1)});
    tx.update(userRef, {activeRentalId: FieldValue.delete(), unpaidRentalId: rentalId});
    tx.update(rentalRef, {status: 'payment_pending', endStationId: stationId,
      endedAt: FieldValue.serverTimestamp(), minutes, amountCents: cents});
    return {rentalId, minutes, amountCents: cents};
  });
});

exports.createPayment = onCall({secrets: [stripeKey]}, async (request) => {
  const uid = uidOf(request);
  const rentalId = id(dataOf(request).rentalId);
  const ref = db.collection('rentals').doc(rentalId);
  const rental = await ref.get();
  if (!rental.exists || rental.data().userId !== uid ||
      rental.data().status !== 'payment_pending') {
    throw new HttpsError('failed-precondition', 'Төлөх түрээс олдсонгүй.');
  }
  const amount = rental.data().amountCents;
  if (!Number.isInteger(amount) || amount < 1) {
    throw new HttpsError('failed-precondition', 'Төлбөрийн дүн буруу байна.');
  }
  const stripe = new Stripe(stripeKey.value());
  // Retrying (closed sheet, app restart) reuses the open intent, so a rental
  // never has two chargeable intents and the webhook matches the stored id.
  const previousId = rental.data().paymentIntentId;
  if (previousId) {
    const previous = await stripe.paymentIntents.retrieve(previousId);
    if (canReuseIntent(previous, amount)) {
      return {clientSecret: previous.client_secret, amountCents: amount};
    }
    if (previous.status === 'succeeded' || previous.status === 'processing') {
      throw new HttpsError('failed-precondition', 'Төлбөр хийгдсэн, баталгаажихыг хүлээнэ үү.');
    }
  }
  const intent = await stripe.paymentIntents.create({amount, currency: 'usd',
    automatic_payment_methods: {enabled: true}, metadata: {rentalId, userId: uid}},
  {idempotencyKey: `rental-${rentalId}-${previousId || 'first'}`});
  await ref.update({paymentIntentId: intent.id});
  return {clientSecret: intent.client_secret, amountCents: amount};
});

exports.stripeWebhook = onRequest({secrets: [stripeKey, webhookKey]}, async (req, res) => {
  let event;
  try {
    event = new Stripe(stripeKey.value()).webhooks.constructEvent(
      req.rawBody, req.headers['stripe-signature'], webhookKey.value());
  } catch (error) {
    logger.warn('Rejected Stripe webhook', {reason: error.message});
    res.status(400).send('Invalid signature');
    return;
  }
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
          tx.update(ref, {status: 'paid', paidAt: FieldValue.serverTimestamp()});
          const userRef = db.collection('users').doc(rental.data().userId);
          tx.update(userRef, {unpaidRentalId: FieldValue.delete()});
        } else {
          logger.warn('Ignored payment for rental', {rentalId, intentId: intent.id});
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
  const bikeId = id(dataOf(request).bikeId);
  const status = dataOf(request).status;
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
      tx.update(stationRef, {availableCount: FieldValue.increment(delta)});
    }
    tx.update(bikeRef, {status});
    return {bikeId, status};
  });
});

exports.addBike = onCall(async (request) => {
  adminOf(request);
  const bikeId = id(dataOf(request).bikeId);
  const stationId = id(dataOf(request).stationId);
  const bikeRef = db.collection('bikes').doc(bikeId);
  const stationRef = db.collection('stations').doc(stationId);
  return db.runTransaction(async (tx) => {
    const [bike, station] = await Promise.all([tx.get(bikeRef), tx.get(stationRef)]);
    if (bike.exists) throw new HttpsError('already-exists', 'Энэ кодтой дугуй бий.');
    if (!station.exists) throw new HttpsError('not-found', 'Зогсоол олдсонгүй.');
    // Docked bikes of any status take a dock; count them, not availableCount.
    const docked = await dockedCount(tx, stationId);
    if (docked >= station.data().capacity) {
      throw new HttpsError('failed-precondition', 'Зогсоол дүүрсэн байна.');
    }
    tx.create(bikeRef, {stationId, status: 'available'});
    tx.update(stationRef, {availableCount: FieldValue.increment(1)});
    return {bikeId};
  });
});

// Creates a station or edits name, location, capacity and enabled flag.
// availableCount is owned by the rental/bike transactions and never set here.
exports.saveStation = onCall(async (request) => {
  adminOf(request);
  const d = dataOf(request);
  const stationId = id(d.stationId);
  const name = cleanName(d.name);
  if (!name) throw new HttpsError('invalid-argument', 'Нэр 2–60 тэмдэгт байна.');
  const latitude = number(d.latitude, -90, 90, 'Өргөрөг буруу.');
  const longitude = number(d.longitude, -180, 180, 'Уртраг буруу.');
  const capacity = number(d.capacity, 1, 200, 'Багтаамж 1–200 байна.');
  if (!Number.isInteger(capacity)) throw new HttpsError('invalid-argument', 'Багтаамж бүхэл тоо.');
  if (typeof d.enabled !== 'boolean') throw new HttpsError('invalid-argument', 'enabled буруу.');
  const ref = db.collection('stations').doc(stationId);
  return db.runTransaction(async (tx) => {
    const station = await tx.get(ref);
    const fields = {name, capacity, enabled: d.enabled,
      location: new GeoPoint(latitude, longitude)};
    if (station.exists) {
      const docked = await dockedCount(tx, stationId);
      if (capacity < docked) {
        throw new HttpsError('failed-precondition', `Одоо ${docked} дугуй байрлаж байна.`);
      }
      tx.update(ref, fields);
    } else {
      tx.create(ref, {...fields, availableCount: 0});
    }
    return {stationId};
  });
});

// --- Account deletion (required by Google Play and the App Store) ---------

// Deletes the profile and the sign-in account. Rentals are kept, without any
// personal data beyond the uid, as accounting records. A user with a ride in
// progress or an unpaid ride must settle it first.
exports.deleteAccount = onCall(async (request) => {
  const uid = uidOf(request);
  const userRef = db.collection('users').doc(uid);
  await db.runTransaction(async (tx) => {
    const user = await tx.get(userRef);
    if (user.exists && (user.data().activeRentalId || user.data().unpaidRentalId)) {
      throw new HttpsError('failed-precondition',
        'Идэвхтэй эсвэл төлөөгүй аялал байна. Эхлээд дуусгаж, төлнө үү.');
    }
    if (user.exists) tx.delete(userRef);
  });
  await admin.auth().deleteUser(uid);
  logger.info('Account deleted', {uid});
  return {deleted: true};
});
