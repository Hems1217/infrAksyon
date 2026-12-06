const express = require('express');
const { getPool } = require('../config/db');

const router = express.Router();

router.get('/', async (_req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query('SELECT * FROM alerts ORDER BY created_at DESC');
    return res.json({ alerts: rows });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
