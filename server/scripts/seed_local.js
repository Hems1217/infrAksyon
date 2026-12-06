require('dotenv').config();

const bcrypt = require('bcryptjs');
const { initDatabase, getPool } = require('../src/config/db');
const { calculateRoadPriority } = require('../src/utils/priority_calculator');

const ADMIN_USER_ID = '00000000-0000-4000-8000-000000000001';
const TEST_USER_ID = '11111111-1111-4111-8111-111111111111';

async function seed() {
  await initDatabase();
  const pool = getPool();

  const citizenHash = await bcrypt.hash('Password123!', 10);
  const adminHash = await bcrypt.hash('13579', 10);

  // 1. Seed Admin Account
  await pool.query(
    `INSERT INTO users (
      id, full_name, email, password_hash, phone, barangay, address,
      id_type, status, role
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', 'admin')
    ON DUPLICATE KEY UPDATE
      email = VALUES(email),
      full_name = VALUES(full_name),
      password_hash = VALUES(password_hash),
      status = 'approved',
      role = 'admin'`,
    [
      ADMIN_USER_ID,
      'Municipal Engineering Admin',
      'arvics.bigueja@gmail.com',
      adminHash,
      '09170000001',
      'Municipal Engineering Office',
      'Municipal Hall, Brgy. Paclasan, Roxas, Oriental Mindoro',
      'Official LGU Employee ID',
    ]
  );

  // 2. Seed Citizen Account
  await pool.query(
    `INSERT INTO users (
      id, full_name, email, password_hash, phone, barangay, address,
      id_type, status, role
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', 'resident')
    ON DUPLICATE KEY UPDATE
      full_name = VALUES(full_name),
      password_hash = VALUES(password_hash),
      status = 'approved'`,
    [
      TEST_USER_ID,
      'Juan Dela Cruz',
      'test@infraksyon.local',
      citizenHash,
      '09171234567',
      'Brgy. Paclasan',
      'Roxas National Highway, Brgy. Paclasan, Roxas, Oriental Mindoro',
      'Philippine National ID (PhilSys)',
    ]
  );

  // 3. Seed 3 Sample Road Damage Reports inside Roxas, Oriental Mindoro
  //    spanning all 3 Admin Priority Categories:
  //    - Immediate Action
  //    - For Field Inspection
  //    - For Monitoring
  const sampleIncidents = [
    {
      id: '22222222-2222-4222-8222-222222222201',
      reporter_barangay: 'Brgy. Paclasan',
      category: 'Damaged Road / Pothole',
      road_type: 'Asphalt Road',
      damage_type: 'Cracking',
      distress_type: 'Cracking- Crocodile-Wide',
      quantity_measure: 'L: 18.00 m × W: 2.00 m (36.00 sq.m)',
      measure_value: 36.0,
      tv_score: 88,
      rf_score: 85,
      ca_score: 80,
      ei_score: 85,
      description:
        'Severe wide crocodile cracking along the National Road in Brgy. Paclasan, Roxas, Oriental Mindoro.',
      latitude: 12.5835,
      longitude: 121.5152,
      status: 'verified',
      admin_note: 'High traffic volume National Road. Dispatched emergency asphalt crew.',
    },
    {
      id: '22222222-2222-4222-8222-222222222202',
      reporter_barangay: 'Brgy. San Jose',
      category: 'Damaged Road / Pothole',
      road_type: 'Concrete Road',
      damage_type: 'Spalling',
      distress_type: 'Spalling (spalling severity)',
      quantity_measure: 'L: 6.50 m × W: 1.50 m (9.75 sq.m)',
      measure_value: 9.75,
      tv_score: 58,
      rf_score: 55,
      ca_score: 50,
      ei_score: 52,
      description:
        'Concrete joint spalling along the coastal road in Brgy. San Jose, Roxas, Oriental Mindoro.',
      latitude: 12.6132,
      longitude: 121.5418,
      status: 'verified',
      admin_note: 'Scheduled for field engineering inspection and concrete joint sealing.',
    },
    {
      id: '22222222-2222-4222-8222-222222222203',
      reporter_barangay: 'Brgy. Odiong',
      category: 'Damaged Road / Pothole',
      road_type: 'Concrete Road',
      damage_type: 'Scaling',
      distress_type: 'Scaling-Minor',
      quantity_measure: 'Length: 3.00 m',
      measure_value: 3.0,
      tv_score: 25,
      rf_score: 25,
      ca_score: 20,
      ei_score: 20,
      description:
        'Minor surface scaling along municipal road in Brgy. Odiong, Roxas, Oriental Mindoro.',
      latitude: 12.5965,
      longitude: 121.5015,
      status: 'resolved',
      admin_note: 'Logged for routine quarterly pavement condition monitoring.',
    },
  ];

  for (const item of sampleIncidents) {
    const calc = calculateRoadPriority({
      roadType: item.road_type,
      damageType: item.damage_type,
      distressType: item.distress_type,
      measureValue: item.measure_value,
      tvScore: item.tv_score,
      rfScore: item.rf_score,
      caScore: item.ca_score,
      eiScore: item.ei_score,
    });

    await pool.query(
      `INSERT INTO incidents (
        id, reporter_uid, reporter_name, reporter_barangay, category,
        road_type, damage_type, distress_type, quantity_measure,
        measure_value, weight_factor, sdwf, vci,
        tv_score, rf_score, ca_score, ei_score, priority_score, priority_category,
        description, photo_url, latitude, longitude, status, admin_note
      ) VALUES (?, ?, 'Juan Dela Cruz', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?, ?)
      ON DUPLICATE KEY UPDATE
        reporter_barangay = VALUES(reporter_barangay),
        category = VALUES(category),
        road_type = VALUES(road_type),
        damage_type = VALUES(damage_type),
        distress_type = VALUES(distress_type),
        quantity_measure = VALUES(quantity_measure),
        measure_value = VALUES(measure_value),
        weight_factor = VALUES(weight_factor),
        sdwf = VALUES(sdwf),
        vci = VALUES(vci),
        tv_score = VALUES(tv_score),
        rf_score = VALUES(rf_score),
        ca_score = VALUES(ca_score),
        ei_score = VALUES(ei_score),
        priority_score = VALUES(priority_score),
        priority_category = VALUES(priority_category),
        description = VALUES(description),
        latitude = VALUES(latitude),
        longitude = VALUES(longitude),
        status = VALUES(status),
        admin_note = VALUES(admin_note)`,
      [
        item.id,
        TEST_USER_ID,
        item.reporter_barangay,
        item.category,
        item.road_type,
        item.damage_type,
        item.distress_type,
        item.quantity_measure,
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
        item.description,
        item.latitude,
        item.longitude,
        item.status,
        item.admin_note,
      ]
    );
  }

  const sampleAlerts = [
    {
      id: '33333333-3333-4333-8333-333333333301',
      title: 'Scheduled Road Patching — National Highway',
      message:
        'Municipal Engineering crews will conduct asphalt resurfacing along the National Road in Brgy. Paclasan & Brgy. Bagumbayan from 8:00 AM to 4:00 PM this Saturday.',
      severity: 'advisory',
      target_barangay: 'Brgy. Paclasan',
    },
    {
      id: '33333333-3333-4333-8333-333333333302',
      title: 'Drainage Desilting Drive Completed',
      message:
        'Phase 1 storm drain clearing across Brgy. Dangay, Brgy. San Jose, and Brgy. Victoria is now complete ahead of rainy season.',
      severity: 'info',
      target_barangay: 'All Barangays',
    },
  ];

  for (const alert of sampleAlerts) {
    await pool.query(
      `INSERT INTO alerts (id, title, message, severity, target_barangay)
       VALUES (?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         title = VALUES(title),
         message = VALUES(message),
         severity = VALUES(severity)`,
      [alert.id, alert.title, alert.message, alert.severity, alert.target_barangay]
    );
  }

  const sampleNotifications = [
    {
      id: '44444444-4444-4444-8444-444444444401',
      title: 'Your Road Report was Classified: Immediate Action',
      body: 'Your Asphalt Road report in Brgy. San Jose has been prioritized for Immediate Action by City Engineering.',
      type: 'incident_update',
      is_read: 0,
    },
    {
      id: '44444444-4444-4444-8444-444444444402',
      title: 'Field Inspection Scheduled',
      body: 'Your Concrete Road Spalling report is queued For Field Inspection.',
      type: 'incident_update',
      is_read: 1,
    },
  ];

  for (const notif of sampleNotifications) {
    await pool.query(
      `INSERT INTO notifications (id, user_uid, title, body, type, is_read)
       VALUES (?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE
         title = VALUES(title),
         body = VALUES(body)`,
      [notif.id, TEST_USER_ID, notif.title, notif.body, notif.type, notif.is_read]
    );
  }

  console.log('[infrAksyon Seed] Local seed data ready!');
  console.log('  Admin Account   : admin@infraksyon.local / Admin123!');
  console.log('  Citizen Account : test@infraksyon.local / Password123!');
  console.log('  Sample Reports  : 3 prioritized road reports (Immediate Action, For Field Inspection, For Monitoring)');
  process.exit(0);
}

seed().catch((err) => {
  console.error('\n[infrAksyon Seed Failed]', err.message);
  if (err.code === 'ECONNREFUSED') {
    console.error('>> MySQL is not running on 127.0.0.1:3306.');
    console.error('>> Please open XAMPP Control Panel and click "Start" next to MySQL, or run C:\\xampp\\mysql_start.bat\n');
  }
  process.exit(1);
});
