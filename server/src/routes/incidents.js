const express = require('express');
const { v4: uuidv4 } = require('uuid');
const { getPool } = require('../config/db');
const { authenticateToken, requireApproved, requireAdmin } = require('../middleware/auth');
const { emitToUser, broadcast } = require('../socket');
const { calculateRoadPriority } = require('../utils/priority_calculator');

const router = express.Router();

const ALLOWED_CATEGORIES = new Set([
  'Damaged Road / Pothole',
  'Broken Streetlight',
  'Clogged Drainage',
  'Damaged Bridge / Sidewalk',
  'Leaking Water Pipe',
  'Leaning Utility Post / Cable',
  'Other Public Facility',
]);

function extractNumericMeasure(reqBody) {
  if (Number.isFinite(Number(reqBody.measure_value)) && Number(reqBody.measure_value) > 0) {
    return Number(reqBody.measure_value);
  }
  const l = Number(reqBody.length_m);
  const w = Number(reqBody.width_m);
  if (Number.isFinite(l) && l > 0 && Number.isFinite(w) && w > 0) {
    return Math.max(l * w, l, w);
  }
  if (Number.isFinite(l) && l > 0) return l;
  if (Number.isFinite(w) && w > 0) return w;

  const qStr = String(reqBody.quantity_measure || '');
  const matches = qStr.match(/(\d+(\.\d+)?)/g);
  if (matches && matches.length > 0) {
    const nums = matches.map(Number).filter((n) => Number.isFinite(n) && n > 0);
    if (nums.length > 0) return Math.max(...nums);
  }
  return 2.0;
}

router.post('/', authenticateToken, requireApproved, async (req, res, next) => {
  try {
    const roadType = req.body.road_type ? String(req.body.road_type).trim() : null;
    const damageType = req.body.damage_type ? String(req.body.damage_type).trim() : null;
    const distressType = req.body.distress_type ? String(req.body.distress_type).trim() : null;
    const quantityMeasure = req.body.quantity_measure
      ? String(req.body.quantity_measure).trim()
      : null;
    const capturedAtRaw = req.body.captured_at ? new Date(req.body.captured_at) : null;
    const capturedAt =
      capturedAtRaw && !Number.isNaN(capturedAtRaw.getTime()) ? capturedAtRaw : null;

    let category = String(req.body.category || '').trim();
    if (!category && roadType) {
      category = 'Damaged Road / Pothole';
    }

    const measureValue = extractNumericMeasure(req.body);
    const priorityCalc = calculateRoadPriority({
      roadType: roadType || 'Asphalt Road',
      damageType: damageType || 'Cracking',
      distressType: distressType || 'Cracking-Crocodile -Narrow',
      measureValue,
      tvScore: req.body.tv_score,
      rfScore: req.body.rf_score,
      caScore: req.body.ca_score,
      eiScore: req.body.ei_score,
    });

    let description = String(req.body.description || '').trim();
    if (!description && roadType) {
      const parts = [
        roadType,
        damageType ? `Defect: ${damageType}` : null,
        distressType ? `Distress: ${distressType}` : null,
        quantityMeasure ? `Measure: ${quantityMeasure}` : null,
      ].filter(Boolean);
      description = parts.join(' · ');
    }

    const photoUrl = req.body.photo_url ? String(req.body.photo_url).trim() : null;
    const latitude = Number(req.body.latitude);
    const longitude = Number(req.body.longitude);

    if (!category || !ALLOWED_CATEGORIES.has(category)) {
      return res.status(400).json({ error: 'Please select a valid infrastructure category.' });
    }
    if (description.length < 6) {
      return res.status(400).json({
        error: 'Please provide report details (at least 6 characters).',
      });
    }
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return res.status(400).json({ error: 'Valid GPS coordinates are required.' });
    }

    const pool = getPool();
    const id = uuidv4();

    await pool.query(
      `INSERT INTO incidents (
        id, reporter_uid, reporter_name, reporter_barangay,
        category, road_type, damage_type, distress_type, quantity_measure,
        measure_value, weight_factor, sdwf, vci,
        tv_score, rf_score, ca_score, ei_score, priority_score, priority_category,
        captured_at, description, photo_url, latitude, longitude, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending')`,
      [
        id,
        req.user.id,
        req.user.full_name,
        req.user.barangay,
        category,
        roadType,
        damageType,
        distressType,
        quantityMeasure,
        priorityCalc.measureValue,
        priorityCalc.weightFactor,
        priorityCalc.sdwf,
        priorityCalc.vci,
        priorityCalc.tvScore,
        priorityCalc.rfScore,
        priorityCalc.caScore,
        priorityCalc.eiScore,
        priorityCalc.priorityScore,
        priorityCalc.priorityCategory,
        capturedAt,
        description,
        photoUrl,
        latitude,
        longitude,
      ]
    );

    const [rows] = await pool.query('SELECT * FROM incidents WHERE id = ? LIMIT 1', [id]);
    const incident = rows[0];

    const notifId = uuidv4();
    const summaryLabel = roadType && distressType ? `${roadType} (${distressType})` : category;
    await pool.query(
      `INSERT INTO notifications (id, user_uid, title, body, type, is_read)
       VALUES (?, ?, ?, ?, 'incident_update', 0)`,
      [
        notifId,
        req.user.id,
        'Report Submitted',
        `Your "${summaryLabel}" report was classified as "${priorityCalc.priorityCategory}" (P=${priorityCalc.priorityScore}).`,
      ]
    );

    const [notifRows] = await pool.query('SELECT * FROM notifications WHERE id = ? LIMIT 1', [
      notifId,
    ]);

    broadcast('incident:new', incident);
    if (notifRows.length) {
      emitToUser(req.user.id, 'notification:new', notifRows[0]);
    }

    return res.status(201).json({ incident });
  } catch (err) {
    return next(err);
  }
});

router.get('/mine', authenticateToken, async (req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM incidents WHERE reporter_uid = ? ORDER BY created_at DESC',
      [req.user.id]
    );
    return res.json({ incidents: rows });
  } catch (err) {
    return next(err);
  }
});

router.get('/live', async (_req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query(
      `SELECT * FROM incidents
       WHERE status IN ('verified', 'resolved')
       ORDER BY priority_score DESC, created_at DESC`
    );
    return res.json({ incidents: rows });
  } catch (err) {
    return next(err);
  }
});

// Admin endpoint: fetch all incidents sorted by Prioritization Formula score P
router.get('/admin', authenticateToken, requireAdmin, async (_req, res, next) => {
  try {
    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM incidents ORDER BY priority_score DESC, created_at DESC'
    );
    return res.json({ incidents: rows });
  } catch (err) {
    return next(err);
  }
});

// Admin endpoint: update status, admin_note, and/or recalculate prioritization parameters
router.patch('/:id/status', authenticateToken, requireAdmin, async (req, res, next) => {
  try {
    const { id } = req.params;
    const pool = getPool();
    const [existingRows] = await pool.query('SELECT * FROM incidents WHERE id = ? LIMIT 1', [id]);
    if (!existingRows.length) {
      return res.status(404).json({ error: 'Incident not found.' });
    }
    const current = existingRows[0];

    const status = req.body.status
      ? String(req.body.status).trim()
      : current.status;
    const adminNote =
      req.body.admin_note !== undefined
        ? String(req.body.admin_note || '').trim() || null
        : current.admin_note;

    if (!['pending', 'verified', 'rejected', 'resolved'].includes(status)) {
      return res.status(400).json({ error: 'Invalid status value.' });
    }

    const recalc = calculateRoadPriority({
      roadType: current.road_type || 'Asphalt Road',
      damageType: current.damage_type || 'Cracking',
      distressType: current.distress_type || 'Cracking-Crocodile -Narrow',
      measureValue:
        req.body.measure_value !== undefined
          ? Number(req.body.measure_value)
          : current.measure_value || 2.0,
      tvScore: req.body.tv_score !== undefined ? Number(req.body.tv_score) : current.tv_score,
      rfScore: req.body.rf_score !== undefined ? Number(req.body.rf_score) : current.rf_score,
      caScore: req.body.ca_score !== undefined ? Number(req.body.ca_score) : current.ca_score,
      eiScore: req.body.ei_score !== undefined ? Number(req.body.ei_score) : current.ei_score,
    });

    const priorityCategory = req.body.priority_category
      ? String(req.body.priority_category).trim()
      : recalc.priorityCategory;

    await pool.query(
      `UPDATE incidents SET
        status = ?,
        admin_note = ?,
        measure_value = ?,
        weight_factor = ?,
        sdwf = ?,
        vci = ?,
        tv_score = ?,
        rf_score = ?,
        ca_score = ?,
        ei_score = ?,
        priority_score = ?,
        priority_category = ?
       WHERE id = ?`,
      [
        status,
        adminNote,
        recalc.measureValue,
        recalc.weightFactor,
        recalc.sdwf,
        recalc.vci,
        recalc.tvScore,
        recalc.rfScore,
        recalc.caScore,
        recalc.eiScore,
        recalc.priorityScore,
        priorityCategory,
        id,
      ]
    );

    const [rows] = await pool.query('SELECT * FROM incidents WHERE id = ? LIMIT 1', [id]);
    const incident = rows[0];

    broadcast('incident:updated', incident);

    const notifId = uuidv4();
    const labelMap = {
      verified: 'Verified',
      resolved: 'Repair Completed / Resolved',
      rejected: 'Closed / Not Verified',
      pending: 'Under Evaluation',
    };
    const title = `Report ${labelMap[status]} (${incident.priority_category})`;
    const body = `Your ${incident.road_type || incident.category} report is marked as ${labelMap[status]} [${incident.priority_category}, P=${incident.priority_score}].`;

    await pool.query(
      `INSERT INTO notifications (id, user_uid, title, body, type, is_read)
       VALUES (?, ?, ?, ?, 'incident_update', 0)`,
      [notifId, incident.reporter_uid, title, body]
    );

    const [notifRows] = await pool.query('SELECT * FROM notifications WHERE id = ? LIMIT 1', [
      notifId,
    ]);
    if (notifRows.length) {
      emitToUser(incident.reporter_uid, 'notification:new', notifRows[0]);
    }

    return res.json({ incident });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
