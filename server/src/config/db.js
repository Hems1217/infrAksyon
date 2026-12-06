const mysql = require('mysql2/promise');
const bcrypt = require('bcryptjs');
const { calculateRoadPriority } = require('../utils/priority_calculator');

function parseMysqlUrl(rawUrl) {
  if (!rawUrl) return null;
  try {
    const parsed = new URL(rawUrl);
    return {
      host: parsed.hostname,
      port: Number(parsed.port || 3306),
      user: decodeURIComponent(parsed.username || ''),
      password: decodeURIComponent(parsed.password || ''),
      database: parsed.pathname.replace(/^\/+/, '') || 'railway',
    };
  } catch (_) {
    return null;
  }
}

const urlCfg = parseMysqlUrl(process.env.MYSQL_URL || process.env.DATABASE_URL);

const dbConfig = {
  host:
    urlCfg?.host ||
    process.env.DB_HOST ||
    process.env.MYSQLHOST ||
    '127.0.0.1',
  port: Number(
    urlCfg?.port ||
      process.env.DB_PORT ||
      process.env.MYSQLPORT ||
      3306
  ),
  user:
    urlCfg?.user ||
    process.env.DB_USER ||
    process.env.MYSQLUSER ||
    'root',
  password:
    urlCfg?.password ??
    process.env.DB_PASSWORD ??
    process.env.MYSQLPASSWORD ??
    '',
  database:
    urlCfg?.database ||
    process.env.DB_NAME ||
    process.env.MYSQLDATABASE ||
    'infraksyon',
  waitForConnections: true,
  connectionLimit: Number(process.env.DB_POOL_LIMIT || 10),
  queueLimit: 0,
  timezone: '+00:00',
  ...(process.env.DB_SSL === 'true' || process.env.MYSQL_SSL === 'true'
    ? { ssl: { rejectUnauthorized: false } }
    : {}),
};

let pool;

function getPool() {
  if (!pool) {
    pool = mysql.createPool(dbConfig);
  }
  return pool;
}

function isLocalHost(host) {
  return host === '127.0.0.1' || host === 'localhost' || host === '::1';
}

async function ensureDatabaseExists() {
  const dbName = dbConfig.database;
  // On Railway / managed MySQL the target database already exists and users may
  // lack global CREATE DATABASE privileges, so only attempt bootstrap on local
  // or swallow permission errors cleanly.
  let bootstrapConn;
  try {
    bootstrapConn = await mysql.createConnection({
      host: dbConfig.host,
      port: dbConfig.port,
      user: dbConfig.user,
      password: dbConfig.password,
      ...(dbConfig.ssl ? { ssl: dbConfig.ssl } : {}),
    });
    await bootstrapConn.query(
      `CREATE DATABASE IF NOT EXISTS \`${dbName}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`
    );
  } catch (err) {
    if (isLocalHost(dbConfig.host)) {
      throw err;
    }
    console.warn('[infrAksyon DB] Skipping CREATE DATABASE (using pre-provisioned schema):', err.message);
  } finally {
    if (bootstrapConn) {
      await bootstrapConn.end().catch(() => {});
    }
  }
}

async function initDatabase() {
  const dbName = dbConfig.database;
  await ensureDatabaseExists();

  const activePool = getPool();

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS users (
      id VARCHAR(36) PRIMARY KEY,
      full_name VARCHAR(150) NOT NULL,
      email VARCHAR(255) NOT NULL UNIQUE,
      password_hash VARCHAR(255) NOT NULL,
      phone VARCHAR(40) NOT NULL,
      age INT DEFAULT NULL,
      barangay VARCHAR(120) NOT NULL,
      address TEXT NOT NULL,
      id_type VARCHAR(100) NOT NULL,
      id_photo_url VARCHAR(500) DEFAULT NULL,
      selfie_url VARCHAR(500) DEFAULT NULL,
      status ENUM('pending', 'approved', 'rejected') NOT NULL DEFAULT 'pending',
      role ENUM('resident', 'admin') NOT NULL DEFAULT 'resident',
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS email_verifications (
      email VARCHAR(255) PRIMARY KEY,
      code_hash VARCHAR(255) NOT NULL,
      code_expires DATETIME NOT NULL,
      verified TINYINT(1) NOT NULL DEFAULT 0,
      verified_at DATETIME DEFAULT NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS password_resets (
      email VARCHAR(255) PRIMARY KEY,
      code_hash VARCHAR(255) NOT NULL,
      code_expires DATETIME NOT NULL,
      used TINYINT(1) NOT NULL DEFAULT 0,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS uploaded_images (
      id VARCHAR(80) PRIMARY KEY,
      mime_type VARCHAR(100) NOT NULL,
      data LONGBLOB NOT NULL,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS incidents (
      id VARCHAR(36) PRIMARY KEY,
      reporter_uid VARCHAR(36) NOT NULL,
      reporter_name VARCHAR(150) NOT NULL,
      reporter_barangay VARCHAR(120) NOT NULL,
      category VARCHAR(120) NOT NULL,
      road_type VARCHAR(60) DEFAULT NULL,
      damage_type VARCHAR(100) DEFAULT NULL,
      distress_type VARCHAR(120) DEFAULT NULL,
      quantity_measure VARCHAR(120) DEFAULT NULL,
      measure_value DOUBLE DEFAULT NULL,
      weight_factor DOUBLE DEFAULT NULL,
      sdwf DOUBLE DEFAULT NULL,
      vci DOUBLE DEFAULT NULL,
      tv_score DOUBLE DEFAULT 50,
      rf_score DOUBLE DEFAULT 50,
      ca_score DOUBLE DEFAULT 50,
      ei_score DOUBLE DEFAULT 50,
      priority_score DOUBLE DEFAULT NULL,
      priority_category VARCHAR(60) DEFAULT 'For Monitoring',
      captured_at DATETIME DEFAULT NULL,
      description TEXT NOT NULL,
      photo_url VARCHAR(500) DEFAULT NULL,
      latitude DOUBLE NOT NULL,
      longitude DOUBLE NOT NULL,
      status ENUM('pending', 'verified', 'rejected', 'resolved') NOT NULL DEFAULT 'pending',
      admin_note TEXT DEFAULT NULL,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_incidents_reporter (reporter_uid),
      INDEX idx_incidents_status (status),
      CONSTRAINT fk_incidents_user FOREIGN KEY (reporter_uid) REFERENCES users(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  // Safe auto-migration for existing tables
  const [userCols] = await activePool.query(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = ? AND TABLE_NAME = 'users'`,
    [dbName]
  );
  const existingUserCols = new Set(userCols.map((c) => c.COLUMN_NAME));
  if (!existingUserCols.has('age')) {
    await activePool.query('ALTER TABLE users ADD COLUMN age INT DEFAULT NULL AFTER phone');
  }

  const [cols] = await activePool.query(
    `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
     WHERE TABLE_SCHEMA = ? AND TABLE_NAME = 'incidents'`,
    [dbName]
  );
  const existingCols = new Set(cols.map((c) => c.COLUMN_NAME));
  const migrations = [
    ['road_type', 'ALTER TABLE incidents ADD COLUMN road_type VARCHAR(60) DEFAULT NULL AFTER category'],
    ['damage_type', 'ALTER TABLE incidents ADD COLUMN damage_type VARCHAR(100) DEFAULT NULL AFTER road_type'],
    ['distress_type', 'ALTER TABLE incidents ADD COLUMN distress_type VARCHAR(120) DEFAULT NULL AFTER damage_type'],
    ['quantity_measure', 'ALTER TABLE incidents ADD COLUMN quantity_measure VARCHAR(120) DEFAULT NULL AFTER distress_type'],
    ['measure_value', 'ALTER TABLE incidents ADD COLUMN measure_value DOUBLE DEFAULT NULL AFTER quantity_measure'],
    ['weight_factor', 'ALTER TABLE incidents ADD COLUMN weight_factor DOUBLE DEFAULT NULL AFTER measure_value'],
    ['sdwf', 'ALTER TABLE incidents ADD COLUMN sdwf DOUBLE DEFAULT NULL AFTER weight_factor'],
    ['vci', 'ALTER TABLE incidents ADD COLUMN vci DOUBLE DEFAULT NULL AFTER sdwf'],
    ['tv_score', 'ALTER TABLE incidents ADD COLUMN tv_score DOUBLE DEFAULT 50 AFTER vci'],
    ['rf_score', 'ALTER TABLE incidents ADD COLUMN rf_score DOUBLE DEFAULT 50 AFTER tv_score'],
    ['ca_score', 'ALTER TABLE incidents ADD COLUMN ca_score DOUBLE DEFAULT 50 AFTER rf_score'],
    ['ei_score', 'ALTER TABLE incidents ADD COLUMN ei_score DOUBLE DEFAULT 50 AFTER ca_score'],
    ['priority_score', 'ALTER TABLE incidents ADD COLUMN priority_score DOUBLE DEFAULT NULL AFTER ei_score'],
    ['priority_category', "ALTER TABLE incidents ADD COLUMN priority_category VARCHAR(60) DEFAULT 'For Monitoring' AFTER priority_score"],
    ['captured_at', 'ALTER TABLE incidents ADD COLUMN captured_at DATETIME DEFAULT NULL AFTER priority_category'],
  ];
  for (const [colName, sql] of migrations) {
    if (!existingCols.has(colName)) {
      await activePool.query(sql);
    }
  }

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS alerts (
      id VARCHAR(36) PRIMARY KEY,
      title VARCHAR(200) NOT NULL,
      message TEXT NOT NULL,
      severity ENUM('info', 'advisory', 'urgent') NOT NULL DEFAULT 'advisory',
      target_barangay VARCHAR(120) DEFAULT 'All Barangays',
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  await activePool.query(`
    CREATE TABLE IF NOT EXISTS notifications (
      id VARCHAR(36) PRIMARY KEY,
      user_uid VARCHAR(36) NOT NULL,
      title VARCHAR(200) NOT NULL,
      body TEXT NOT NULL,
      type VARCHAR(60) NOT NULL DEFAULT 'incident_update',
      is_read TINYINT(1) NOT NULL DEFAULT 0,
      created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
      INDEX idx_notifications_user (user_uid, is_read),
      CONSTRAINT fk_notifications_user FOREIGN KEY (user_uid) REFERENCES users(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  `);

  // Auto-ensure default Admin account exists on startup
  const adminEmail = (process.env.ADMIN_EMAIL || 'arvics.bigueja@gmail.com')
    .trim()
    .toLowerCase();
  const adminPassword = process.env.ADMIN_PASSWORD || '13579';
  const adminHash = await bcrypt.hash(adminPassword, 10);

  const [existingAdminByEmail] = await activePool.query(
    'SELECT id FROM users WHERE email = ? LIMIT 1',
    [adminEmail]
  );

  if (existingAdminByEmail.length > 0) {
    await activePool.query(
      `UPDATE users
       SET password_hash = ?, role = 'admin', status = 'approved'
       WHERE id = ?`,
      [adminHash, existingAdminByEmail[0].id]
    );
  } else {
    await activePool.query(
      `INSERT INTO users (
        id, full_name, email, password_hash, phone, barangay, address,
        id_type, status, role
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', 'admin')
      ON DUPLICATE KEY UPDATE
        email = VALUES(email),
        password_hash = VALUES(password_hash),
        full_name = VALUES(full_name),
        role = 'admin',
        status = 'approved'`,
      [
        '00000000-0000-4000-8000-000000000001',
        'Municipal Engineering Admin',
        adminEmail,
        adminHash,
        '09170000001',
        'Municipal Engineering Office',
        'Municipal Hall, Brgy. Paclasan, Roxas, Oriental Mindoro',
        'Official LGU Employee ID',
      ]
    );
  }

  // Backfill any existing incidents that don't have priority_score yet
  const [unscored] = await activePool.query(
    'SELECT id, road_type, damage_type, distress_type, measure_value FROM incidents WHERE priority_score IS NULL'
  );
  for (const row of unscored) {
    const calc = calculateRoadPriority({
      roadType: row.road_type || 'Asphalt Road',
      damageType: row.damage_type || 'Cracking',
      distressType: row.distress_type || 'Cracking-Crocodile -Narrow',
      measureValue: row.measure_value || 6,
    });
    await activePool.query(
      `UPDATE incidents SET
        road_type = COALESCE(road_type, 'Asphalt Road'),
        damage_type = COALESCE(damage_type, 'Cracking'),
        distress_type = COALESCE(distress_type, 'Cracking-Crocodile -Narrow'),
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
        calc.measureValue,
        calc.weightFactor,
        calc.sdwf,
        calc.vci,
        calc.tvScore,
        calc.rfScore,
        calc.caScore,
        calc.eiScore,
        calc.priorityScore,
        calc.priorityCategory,
        row.id,
      ]
    );
  }

  return activePool;
}

module.exports = {
  dbConfig,
  getPool,
  initDatabase,
};
