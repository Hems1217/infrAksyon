const crypto = require('crypto');
const express = require('express');
const bcrypt = require('bcryptjs');
const { v4: uuidv4 } = require('uuid');
const { getPool } = require('../config/db');
const { signToken, sanitizeUser } = require('../utils/jwt');
const { sendOtpEmail } = require('../utils/mailer');
const { authenticateToken } = require('../middleware/auth');

const router = express.Router();

function isValidEmail(email) {
  return typeof email === 'string' && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

function generateOtpCode() {
  return String(crypto.randomInt(100000, 1000000));
}

function respondWithOtpDelivery(res, delivery, { email, code, sentMessage, devMessage }) {
  if (delivery.delivered) {
    return res.json({
      message: sentMessage,
      email,
      provider: delivery.provider,
    });
  }

  if (delivery.configured) {
    return res.status(502).json({
      error:
        delivery.error ||
        'Unable to send verification code email right now. Please check email delivery configuration.',
    });
  }

  if (process.env.DISABLE_DEV_OTP === 'true') {
    return res.status(503).json({
      error: 'Email verification delivery is not configured on the server.',
    });
  }

  return res.json({
    message: devMessage,
    email,
    devPreviewCode: code,
  });
}

router.post('/send-email-verification', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    if (!isValidEmail(email)) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }

    const pool = getPool();
    const [existingUsers] = await pool.query(
      'SELECT id FROM users WHERE email = ? LIMIT 1',
      [email]
    );
    if (existingUsers.length > 0) {
      return res.status(409).json({ error: 'An account with this email already exists.' });
    }

    const code = generateOtpCode();
    const codeHash = await bcrypt.hash(code, 10);

    await pool.query(
      `INSERT INTO email_verifications (email, code_hash, code_expires, verified, verified_at)
       VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 15 MINUTE), 0, NULL)
       ON DUPLICATE KEY UPDATE
         code_hash = VALUES(code_hash),
         code_expires = VALUES(code_expires),
         verified = 0,
         verified_at = NULL`,
      [email, codeHash]
    );

    const delivery = await sendOtpEmail({ to: email, code, purpose: 'verify' });

    return respondWithOtpDelivery(res, delivery, {
      email,
      code,
      sentMessage: 'Verification code sent to your email.',
      devMessage: 'Verification code generated. Check server console (dev mode).',
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/verify-email-code', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const code = String(req.body.code || '').trim();

    if (!isValidEmail(email) || !/^\d{6}$/.test(code)) {
      return res.status(400).json({ error: 'Valid email and 6-digit code are required.' });
    }

    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM email_verifications WHERE email = ? LIMIT 1',
      [email]
    );

    if (!rows.length) {
      return res.status(400).json({ error: 'No verification request found for this email.' });
    }

    const record = rows[0];
    if (new Date(record.code_expires).getTime() < Date.now()) {
      return res.status(400).json({ error: 'Verification code has expired. Request a new one.' });
    }

    const isMatch = await bcrypt.compare(code, record.code_hash);
    if (!isMatch) {
      return res.status(400).json({ error: 'Invalid verification code.' });
    }

    await pool.query(
      'UPDATE email_verifications SET verified = 1, verified_at = NOW() WHERE email = ?',
      [email]
    );

    return res.json({ message: 'Email verified successfully.', verified: true });
  } catch (err) {
    return next(err);
  }
});

router.post('/register', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');
    const fullName = String(req.body.full_name || '').trim();
    const phone = String(req.body.phone || '').trim();
    const parsedAge =
      req.body.age === undefined || req.body.age === null || req.body.age === ''
        ? null
        : Number(req.body.age);
    const barangay = String(req.body.barangay || '').trim();
    const address = String(req.body.address || '').trim();
    const idType = String(req.body.id_type || '').trim();
    const idPhotoUrl = req.body.id_photo_url ? String(req.body.id_photo_url).trim() : null;
    const selfieUrl = req.body.selfie_url ? String(req.body.selfie_url).trim() : null;
    const inlineOtp = req.body.otp_code ? String(req.body.otp_code).trim() : '';

    if (!isValidEmail(email) || password.length < 8) {
      return res.status(400).json({
        error: 'Valid email and password (at least 8 characters) are required.',
      });
    }

    if (parsedAge === null || !Number.isInteger(parsedAge) || parsedAge < 15 || parsedAge > 120) {
      return res.status(400).json({
        error: 'Please enter a valid age (15 to 120).',
      });
    }

    if (!fullName || !phone || !barangay || !address || !idType) {
      return res.status(400).json({
        error: 'Please complete all personal, address, and ID details.',
      });
    }

    const pool = getPool();

    const [verifRows] = await pool.query(
      'SELECT * FROM email_verifications WHERE email = ? LIMIT 1',
      [email]
    );
    let isVerified = Boolean(verifRows.length && verifRows[0].verified === 1);
    if (!isVerified && verifRows.length && /^\d{6}$/.test(inlineOtp)) {
      const record = verifRows[0];
      if (new Date(record.code_expires).getTime() >= Date.now()) {
        const otpMatch = await bcrypt.compare(inlineOtp, record.code_hash);
        if (otpMatch) {
          await pool.query(
            'UPDATE email_verifications SET verified = 1, verified_at = NOW() WHERE email = ?',
            [email]
          );
          isVerified = true;
        }
      }
    }
    if (!isVerified) {
      return res.status(400).json({
        error: 'Please enter and verify the 6-digit OTP code sent to your email.',
      });
    }

    const [existingUsers] = await pool.query(
      'SELECT id FROM users WHERE email = ? LIMIT 1',
      [email]
    );
    if (existingUsers.length > 0) {
      return res.status(409).json({ error: 'This email is already registered.' });
    }

    const id = uuidv4();
    const passwordHash = await bcrypt.hash(password, 10);

    await pool.query(
      `INSERT INTO users (
        id, full_name, email, password_hash, phone, age, barangay, address,
        id_type, id_photo_url, selfie_url, status, role
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pending', 'resident')`,
      [id, fullName, email, passwordHash, phone, parsedAge, barangay, address, idType, idPhotoUrl, selfieUrl]
    );

    const notifId = uuidv4();
    await pool.query(
      `INSERT INTO notifications (id, user_uid, title, body, type, is_read)
       VALUES (?, ?, ?, ?, 'account_status', 0)`,
      [
        notifId,
        id,
        'Registration Received',
        'Welcome to infrAksyon! Your resident account is currently under verification.',
      ]
    );

    const [userRows] = await pool.query('SELECT * FROM users WHERE id = ? LIMIT 1', [id]);
    const user = sanitizeUser(userRows[0]);
    const token = signToken(user);

    return res.status(201).json({ token, user });
  } catch (err) {
    return next(err);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const password = String(req.body.password || '');

    if (!isValidEmail(email) || !password) {
      return res.status(400).json({ error: 'Email and password are required.' });
    }

    const pool = getPool();
    const [rows] = await pool.query('SELECT * FROM users WHERE email = ? LIMIT 1', [email]);
    if (!rows.length) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    const userRow = rows[0];
    const valid = await bcrypt.compare(password, userRow.password_hash);
    if (!valid) {
      return res.status(401).json({ error: 'Invalid email or password.' });
    }

    const user = sanitizeUser(userRow);
    const token = signToken(user);

    return res.json({ token, user });
  } catch (err) {
    return next(err);
  }
});

router.get('/me', authenticateToken, (req, res) => {
  return res.json({ user: req.user });
});

router.post('/forgot-password', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    if (!isValidEmail(email)) {
      return res.status(400).json({ error: 'Please enter a valid email address.' });
    }

    const pool = getPool();
    const [users] = await pool.query('SELECT id FROM users WHERE email = ? LIMIT 1', [email]);
    if (!users.length) {
      return res.status(404).json({ error: 'No account found with that email address.' });
    }

    const code = generateOtpCode();
    const codeHash = await bcrypt.hash(code, 10);

    await pool.query(
      `INSERT INTO password_resets (email, code_hash, code_expires, used)
       VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 15 MINUTE), 0)
       ON DUPLICATE KEY UPDATE
         code_hash = VALUES(code_hash),
         code_expires = VALUES(code_expires),
         used = 0`,
      [email, codeHash]
    );

    const delivery = await sendOtpEmail({ to: email, code, purpose: 'reset' });

    return respondWithOtpDelivery(res, delivery, {
      email,
      code,
      sentMessage: 'Password reset code sent to your email.',
      devMessage: 'Password reset code generated. Check server console (dev mode).',
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/reset-password', async (req, res, next) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const code = String(req.body.code || '').trim();
    const newPassword = String(req.body.new_password || req.body.password || '');

    if (!isValidEmail(email) || !/^\d{6}$/.test(code)) {
      return res.status(400).json({ error: 'Valid email and 6-digit code are required.' });
    }
    if (newPassword.length < 8) {
      return res.status(400).json({ error: 'New password must be at least 8 characters.' });
    }

    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT * FROM password_resets WHERE email = ? AND used = 0 LIMIT 1',
      [email]
    );
    if (!rows.length) {
      return res.status(400).json({ error: 'No active password reset request found.' });
    }

    const record = rows[0];
    if (new Date(record.code_expires).getTime() < Date.now()) {
      return res.status(400).json({ error: 'Reset code has expired. Please request a new one.' });
    }

    const isMatch = await bcrypt.compare(code, record.code_hash);
    if (!isMatch) {
      return res.status(400).json({ error: 'Invalid password reset code.' });
    }

    const passwordHash = await bcrypt.hash(newPassword, 10);
    await pool.query('UPDATE users SET password_hash = ? WHERE email = ?', [passwordHash, email]);
    await pool.query('UPDATE password_resets SET used = 1 WHERE email = ?', [email]);

    return res.json({ message: 'Password reset successful. You can now log in.' });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
