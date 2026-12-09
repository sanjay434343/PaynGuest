const crypto = require('crypto');

const DAILY_LIMIT = Number(process.env.DAILY_LIMIT || 450);
const RATE_WINDOW_MS = 60 * 1000; // 1 minute
const MAX_PER_MINUTE = Number(process.env.MAX_PER_MINUTE || 20);
const DEDUP_WINDOW_MS = Number(process.env.DEDUP_WINDOW_MS || 60 * 1000);
const CONCURRENCY = Number(process.env.CONCURRENCY || 3);

// In-memory state (persists across warm serverless invocations)
const state = {
  active: 0,
  queue: [],
  recentHashes: new Map(), // hash -> expiresAt
  ipHits: new Map(),       // ip -> [timestamps]
  dailyCount: 0,
  dailyDate: new Date().toISOString().slice(0, 10),
  stats: { sent: 0, deduplicated: 0, rateLimited: 0, failed: 0 },
};

function _resetDailyIfNeeded() {
  const today = new Date().toISOString().slice(0, 10);
  if (state.dailyDate !== today) {
    state.dailyDate = today;
    state.dailyCount = 0;
  }
}

function _checkRateLimit(ip) {
  _resetDailyIfNeeded();
  if (state.dailyCount >= DAILY_LIMIT) {
    state.stats.rateLimited++;
    return 'Daily send limit reached.';
  }

  const now = Date.now();
  const hits = (state.ipHits.get(ip) || []).filter((t) => now - t < RATE_WINDOW_MS);
  if (hits.length >= MAX_PER_MINUTE) {
    state.stats.rateLimited++;
    return 'Too many requests. Please slow down.';
  }
  hits.push(now);
  state.ipHits.set(ip, hits);
  return null;
}

function _isDuplicate(keyPayload) {
  const now = Date.now();
  for (const [k, exp] of state.recentHashes.entries()) {
    if (exp <= now) state.recentHashes.delete(k);
  }
  const hash = crypto
    .createHash('sha256')
    .update(JSON.stringify(keyPayload))
    .digest('hex');

  if (state.recentHashes.has(hash)) {
    state.stats.deduplicated++;
    return true;
  }
  state.recentHashes.set(hash, now + DEDUP_WINDOW_MS);
  return false;
}

function _drainQueue() {
  while (state.active < CONCURRENCY && state.queue.length > 0) {
    const job = state.queue.shift();
    state.active++;
    Promise.resolve()
      .then(job.fn)
      .then((result) => {
        state.dailyCount++;
        state.stats.sent++;
        job.resolve(result);
      })
      .catch((err) => {
        state.stats.failed++;
        job.reject(err);
      })
      .finally(() => {
        state.active--;
        _drainQueue();
      });
  }
}

async function dispatch({ req, channel, dedupKey, task }) {
  const ip =
    (req.headers['x-forwarded-for'] || '').split(',')[0].trim() ||
    req.socket?.remoteAddress ||
    'unknown';

  const rateError = _checkRateLimit(ip);
  if (rateError) {
    return { status: 429, body: { error: rateError, state: getState() } };
  }

  if (_isDuplicate({ channel, ...dedupKey })) {
    return {
      status: 200,
      body: {
        success: true,
        deduplicated: true,
        message: 'Duplicate message skipped.',
        state: getState(),
      },
    };
  }

  const result = await new Promise((resolve, reject) => {
    state.queue.push({ fn: task, resolve, reject });
    _drainQueue();
  });

  return {
    status: 200,
    body: { success: true, ...result, state: getState() },
  };
}

function getState() {
  return {
    active: state.active,
    queued: state.queue.length,
    dailyCount: state.dailyCount,
    dailyLimit: DAILY_LIMIT,
    stats: state.stats,
  };
}

module.exports = { dispatch, getState };

