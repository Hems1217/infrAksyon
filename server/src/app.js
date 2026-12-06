const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const { getPool, dbConfig } = require('./config/db');
const { isEmailDeliveryConfigured } = require('./utils/mailer');

const authRoutes = require('./routes/auth');
const { uploadRouter, serveUploadedImage, uploadsDir } = require('./routes/upload');
const incidentRoutes = require('./routes/incidents');
const alertRoutes = require('./routes/alerts');
const notificationRoutes = require('./routes/notifications');
const adminRoutes = require('./routes/admin');

function createApp() {
  const app = express();
  app.set('trust proxy', 1);

  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    })
  );
  app.use(
    cors({
      origin: process.env.CORS_ORIGIN || '*',
    })
  );
  app.use(express.json({ limit: '5mb' }));
  app.use(express.urlencoded({ extended: true }));

  app.get('/uploads/:filename', serveUploadedImage);
  app.use('/uploads', express.static(uploadsDir));

  app.get('/', (_req, res) => {
    res.json({
      ok: true,
      service: 'infrAksyon API',
      health: '/api/health',
    });
  });

  app.get('/api/health', async (_req, res) => {
    try {
      const pool = getPool();
      await pool.query('SELECT 1');
      return res.json({
        ok: true,
        service: 'infrAksyon API',
        database: 'connected',
        dbHost: dbConfig.host,
        emailConfigured: isEmailDeliveryConfigured(),
        timestamp: new Date().toISOString(),
      });
    } catch (err) {
      return res.status(503).json({
        ok: false,
        service: 'infrAksyon API',
        database: 'disconnected',
        error: err.message,
      });
    }
  });

  app.use('/api/auth', authRoutes);
  app.use('/api/upload', uploadRouter);
  app.use('/api/incidents', incidentRoutes);
  app.use('/api/alerts', alertRoutes);
  app.use('/api/notifications', notificationRoutes);
  app.use('/api/admin', adminRoutes);

  app.use((_req, res) => {
    res.status(404).json({ error: 'Endpoint not found.' });
  });

  app.use((err, _req, res, _next) => {
    console.error('[infrAksyon API Error]', err);
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(400).json({ error: 'File too large. Maximum size is 10MB.' });
    }
    return res.status(err.status || 500).json({
      error: err.message || 'Internal server error.',
    });
  });

  return app;
}

module.exports = { createApp };
