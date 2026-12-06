const fs = require('fs');
const path = require('path');
const express = require('express');
const multer = require('multer');
const { v4: uuidv4 } = require('uuid');
const { getPool } = require('../config/db');

const router = express.Router();

const uploadsDir = path.resolve(__dirname, '../../uploads');
const allowedExts = new Set(['.jpg', '.jpeg', '.png', '.webp', '.gif']);

function inferMimeType(filename, providedMime) {
  if (providedMime && providedMime.startsWith('image/')) {
    return providedMime;
  }
  const ext = path.extname(filename || '').toLowerCase();
  switch (ext) {
    case '.png':
      return 'image/png';
    case '.webp':
      return 'image/webp';
    case '.gif':
      return 'image/gif';
    default:
      return 'image/jpeg';
  }
}

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    const ext = path.extname(file.originalname || '').toLowerCase();
    const isImageMime = (file.mimetype || '').startsWith('image/');
    if (isImageMime || allowedExts.has(ext)) {
      return cb(null, true);
    }
    return cb(new Error('Only image files (JPG, PNG, WEBP, GIF) are allowed.'));
  },
});

router.post(
  '/',
  upload.fields([
    { name: 'file', maxCount: 1 },
    { name: 'image', maxCount: 1 },
  ]),
  async (req, res, next) => {
    try {
      const uploaded = req.files?.file?.[0] || req.files?.image?.[0];
      if (!uploaded) {
        return res.status(400).json({ error: 'No image file provided.' });
      }

      const ext = path.extname(uploaded.originalname || '').toLowerCase() || '.jpg';
      const safeExt = allowedExts.has(ext) ? ext : '.jpg';
      const filename = `${uuidv4()}${safeExt}`;
      const mimeType = inferMimeType(filename, uploaded.mimetype);

      // Persist in MySQL so photos survive Railway container restarts/redeploys
      const pool = getPool();
      await pool.query(
        'INSERT INTO uploaded_images (id, mime_type, data) VALUES (?, ?, ?)',
        [filename, mimeType, uploaded.buffer]
      );

      return res.status(201).json({
        filename,
        url: `/uploads/${filename}`,
      });
    } catch (err) {
      return next(err);
    }
  }
);

async function serveUploadedImage(req, res, next) {
  try {
    const filename = path.basename(String(req.params.filename || '').trim());
    if (!filename) {
      return res.status(404).json({ error: 'Image not found.' });
    }

    const pool = getPool();
    const [rows] = await pool.query(
      'SELECT mime_type, data FROM uploaded_images WHERE id = ? LIMIT 1',
      [filename]
    );

    if (rows.length > 0) {
      res.set('Content-Type', rows[0].mime_type || 'image/jpeg');
      res.set('Cache-Control', 'public, max-age=31536000, immutable');
      return res.send(rows[0].data);
    }

    // Legacy fallback: serve from local disk if present
    const diskPath = path.join(uploadsDir, filename);
    if (fs.existsSync(diskPath)) {
      return res.sendFile(diskPath);
    }

    return res.status(404).json({ error: 'Image not found.' });
  } catch (err) {
    return next(err);
  }
}

module.exports = {
  uploadRouter: router,
  serveUploadedImage,
  uploadsDir,
};
