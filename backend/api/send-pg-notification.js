const admin = require('firebase-admin');
const { dispatch } = require('../lib/dispatch_service');

if (!admin.apps.length) {
  const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT
    ? JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)
    : null;

  if (serviceAccount) {
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  } else if (
    process.env.FIREBASE_PROJECT_ID &&
    process.env.FIREBASE_CLIENT_EMAIL &&
    process.env.FIREBASE_PRIVATE_KEY
  ) {
    admin.initializeApp({
      credential: admin.credential.cert({
        projectId: process.env.FIREBASE_PROJECT_ID,
        clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
        privateKey: process.env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, '\n'),
      }),
    });
  } else {
    admin.initializeApp();
  }
}

module.exports = async (req, res) => {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const { pgId, pgName, area, minRent, maxRent } = req.body || {};
    if (!pgId || !pgName) {
      return res.status(400).json({ error: 'pgId and pgName are required' });
    }

    const rentText =
      minRent && maxRent ? ` - Rs. ${minRent} to Rs. ${maxRent}` : '';
    const areaText = area ? ` in ${area}` : '';

    const out = await dispatch({
      req,
      channel: 'fcm',
      dedupKey: { pgId, pgName, area, minRent, maxRent },
      task: async () => {
        const messageId = await admin.messaging().send({
          topic: 'all_users',
          notification: {
            title: 'New PG Added on PaynGuest',
            body: `New PG added: ${pgName}${areaText}${rentText}`,
          },
          data: {
            type: 'new_pg',
            pgId: String(pgId),
          },
        });
        return { messageId };
      },
    });

    return res.status(out.status).json(out.body);
  } catch (err) {
    console.error('FCM error:', err);
    return res.status(500).json({ error: err.message });
  }
};
