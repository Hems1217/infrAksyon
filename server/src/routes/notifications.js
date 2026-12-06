const express = require('express');
const { getPool } = require('../config/db');
const { authenticateToken } = require('../middleware/auth');

const router = express.Router();

router.get('/', authenticateToken, async (req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM notifications WHERE user_uid = ? ORDER BY created_at DESC',
      [req.user.id]
    );
    const unreadCount = rows.filter((n) => Number(n.is_read) === 0).length;
    return res.json({ notifications: rows, unreadCount });
  } catch (err) {
    return next(err);
  }
});

router.patch('/:id/read', authenticateToken, async (req, res, next) => {
  try {
    const pool = getPool();
    const { id } = req.params;

    if (id === 'all') {
      await pool.query('UPDATE notifications SET is_read = 1 WHERE user_uid = ?', [
        req.user.id,
      ]);
      return res.json({ ok: true, id: 'all' });
    }

    const [result] = await pool.query(
      'UPDATE notifications SET is_read = 1 WHERE id = ? AND user_uid = ?',
      [id, req.user.id]
    );

    if (result.affectedRows === 0) {
      return res.status(404).json({ error: 'Notification not found.' });
    }

    return res.json({ ok: true, id });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
