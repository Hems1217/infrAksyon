const express = require('express');
const { v4: uuidv4 } = require('uuid');
const { getPool } = require('../config/db');
const { authenticateToken, requireAdmin } = require('../middleware/auth');
const { sanitizeUser } = require('../utils/jwt');
const { emitToUser } = require('../socket');

const router = express.Router();

// List all users for the Admin Users management console
router.get('/users', authenticateToken, requireAdmin, async (_req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM users ORDER BY created_at DESC'
    );
    return res.json({ users: rows.map(sanitizeUser) });
  } catch (err) {
    return next(err);
  }
});

// Approve / reject / set pending status for a resident account
router.patch('/users/:id/status', authenticateToken, requireAdmin, async (req, res, next) => {
  try {
    const { id } = req.params;
    const nextStatus = String(req.body.status || '').trim().toLowerCase();
    if (!['approved', 'pending', 'rejected'].includes(nextStatus)) {
      return res.status(400).json({ error: 'Invalid user status.' });
    }

    const pool = getPool();
    const [existing] = await pool.query('SELECT * FROM users WHERE id = ? LIMIT 1', [id]);
    if (!existing.length) {
      return res.status(404).json({ error: 'User not found.' });
    }

    await pool.query('UPDATE users SET status = ? WHERE id = ?', [nextStatus, id]);
    const [updatedRows] = await pool.query('SELECT * FROM users WHERE id = ? LIMIT 1', [id]);
    const user = sanitizeUser(updatedRows[0]);

    const notifId = uuidv4();
    const statusLabel = nextStatus === 'approved'
      ? 'Approved'
      : nextStatus === 'rejected'
        ? 'Declined'
        : 'Pending Review';
    const body = nextStatus === 'approved'
      ? 'Your infrAksyon resident account has been approved by the Municipal Engineering Office.'
      : nextStatus === 'rejected'
        ? 'Your account verification was declined. Please check your submitted ID details.'
        : 'Your account verification is currently pending review.';

    await pool.query(
      `INSERT INTO notifications (id, user_uid, title, body, type, is_read)
       VALUES (?, ?, ?, ?, 'account_status', 0)`,
      [notifId, id, `Account ${statusLabel}`, body]
    );

    const [notifRows] = await pool.query('SELECT * FROM notifications WHERE id = ? LIMIT 1', [notifId]);
    emitToUser(id, 'user:updated', user);
    if (notifRows.length) {
      emitToUser(id, 'notification:new', notifRows[0]);
    }

    return res.json({ user });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
