const { getPool } = require('../config/db');
const { verifyToken, sanitizeUser } = require('../utils/jwt');

async function authenticateToken(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;

  if (!token) {
    return res.status(401).json({ error: 'Authentication token required.' });
  }

  try {
    const decoded = verifyToken(token);
    const pool = getPool();
    const [rows] = await pool.query('SELECT * FROM users WHERE id = ? LIMIT 1', [decoded.uid]);
    if (!rows.length) {
      return res.status(401).json({ error: 'Account no longer exists.' });
    }
    req.user = sanitizeUser(rows[0]);
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'Invalid or expired session token.' });
  }
}

function requireApproved(req, res, next) {
  if (!req.user || req.user.status !== 'approved') {
    return res.status(403).json({
      error: 'Your resident account is pending approval. Please wait for verification.',
      status: req.user ? req.user.status : 'unknown',
    });
  }
  return next();
}

function requireAdmin(req, res, next) {
  if (!req.user || req.user.role !== 'admin') {
    return res.status(403).json({ error: 'Admin privileges required.' });
  }
  return next();
}

module.exports = {
  authenticateToken,
  requireApproved,
  requireAdmin,
};
