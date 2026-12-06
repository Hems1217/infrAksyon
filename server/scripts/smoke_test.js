require('dotenv').config();

const assert = require('assert');
const http = require('http');
const { initDatabase } = require('../src/config/db');
const { createApp } = require('../src/app');
const { initSocket } = require('../src/socket');

async function runSmokeTest() {
  await initDatabase();
  const app = createApp();
  const server = http.createServer(app);
  initSocket(server);

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}/api`;

  try {
    // 1. Health check
    const healthRes = await fetch(`${baseUrl}/health`);
    assert.strictEqual(healthRes.status, 200, 'GET /api/health should return 200');
    const healthJson = await healthRes.json();
    assert.strictEqual(healthJson.ok, true);
    assert.strictEqual(healthJson.database, 'connected');
    console.log('PASS: GET /api/health');

    // 2. Login seeded test account
    const loginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'test@infraksyon.local',
        password: 'Password123!',
      }),
    });
    assert.strictEqual(loginRes.status, 200, 'POST /api/auth/login should return 200');
    const loginJson = await loginRes.json();
    assert.ok(loginJson.token, 'Login response must include JWT token');
    assert.strictEqual(loginJson.user.status, 'approved');
    console.log('PASS: POST /api/auth/login');

    const authHeaders = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${loginJson.token}`,
    };

    // 3. Auth /me
    const meRes = await fetch(`${baseUrl}/auth/me`, { headers: authHeaders });
    assert.strictEqual(meRes.status, 200);
    const meJson = await meRes.json();
    assert.strictEqual(meJson.user.email, 'test@infraksyon.local');
    console.log('PASS: GET /api/auth/me');

    // 4. Live incidents
    const liveRes = await fetch(`${baseUrl}/incidents/live`);
    assert.strictEqual(liveRes.status, 200);
    const liveJson = await liveRes.json();
    assert.ok(Array.isArray(liveJson.incidents) && liveJson.incidents.length >= 3);
    console.log('PASS: GET /api/incidents/live');

    // 5. My incidents
    const mineRes = await fetch(`${baseUrl}/incidents/mine`, { headers: authHeaders });
    assert.strictEqual(mineRes.status, 200);
    const mineJson = await mineRes.json();
    assert.ok(Array.isArray(mineJson.incidents) && mineJson.incidents.length >= 3);
    console.log('PASS: GET /api/incidents/mine');

    // 5b. Admin login & Prioritized Reports (/api/incidents/admin)
    const adminLoginRes = await fetch(`${baseUrl}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: 'admin@infraksyon.local',
        password: 'Admin123!',
      }),
    });
    assert.strictEqual(adminLoginRes.status, 200);
    const adminLoginJson = await adminLoginRes.json();
    assert.strictEqual(adminLoginJson.user.role, 'admin');

    const adminIncRes = await fetch(`${baseUrl}/incidents/admin`, {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminLoginJson.token}`,
      },
    });
    assert.strictEqual(adminIncRes.status, 200);
    const adminIncJson = await adminIncRes.json();
    assert.ok(Array.isArray(adminIncJson.incidents) && adminIncJson.incidents.length >= 3);
    const categories = new Set(adminIncJson.incidents.map((i) => i.priority_category));
    assert.ok(categories.has('Immediate Action'), 'Includes Immediate Action tier');
    assert.ok(categories.has('For Field Inspection'), 'Includes For Field Inspection tier');
    assert.ok(categories.has('For Monitoring'), 'Includes For Monitoring tier');
    console.log('PASS: GET /api/incidents/admin (Prioritization Formula 3-tier verification)');

    // 5c. Admin users listing (/api/admin/users)
    const adminUsersRes = await fetch(`${baseUrl}/admin/users`, {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${adminLoginJson.token}`,
      },
    });
    assert.strictEqual(adminUsersRes.status, 200);
    const adminUsersJson = await adminUsersRes.json();
    assert.ok(Array.isArray(adminUsersJson.users) && adminUsersJson.users.length >= 2);
    console.log('PASS: GET /api/admin/users');

    // 5d. Persistent MySQL image upload & serve (/api/upload -> GET /uploads/:id)
    const form = new FormData();
    const png1x1 = Buffer.from(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      'base64'
    );
    form.append('file', new Blob([png1x1], { type: 'image/png' }), 'smoke_test.png');
    const upRes = await fetch(`${baseUrl}/upload`, { method: 'POST', body: form });
    assert.strictEqual(upRes.status, 201, 'POST /api/upload should return 201');
    const upJson = await upRes.json();
    assert.ok(upJson.url && upJson.url.startsWith('/uploads/'));
    const imgRes = await fetch(`http://127.0.0.1:${port}${upJson.url}`);
    assert.strictEqual(imgRes.status, 200, 'GET uploaded image from MySQL should return 200');
    console.log('PASS: POST /api/upload & GET /uploads/:id (MySQL LONGBLOB persistence)');

    // 6. Alerts & Notifications
    const alertsRes = await fetch(`${baseUrl}/alerts`);
    assert.strictEqual(alertsRes.status, 200);
    const alertsJson = await alertsRes.json();
    assert.ok(Array.isArray(alertsJson.alerts) && alertsJson.alerts.length >= 2);
    console.log('PASS: GET /api/alerts');

    const notifRes = await fetch(`${baseUrl}/notifications`, { headers: authHeaders });
    assert.strictEqual(notifRes.status, 200);
    const notifJson = await notifRes.json();
    assert.ok(Array.isArray(notifJson.notifications));
    console.log('PASS: GET /api/notifications');

    // 7. Email verification OTP dev preview
    const testEmail = `smoke_${Date.now()}@infraksyon.local`;
    const otpRes = await fetch(`${baseUrl}/auth/send-email-verification`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail }),
    });
    assert.strictEqual(otpRes.status, 200);
    const otpJson = await otpRes.json();
    assert.ok(/^\d{6}$/.test(otpJson.devPreviewCode), 'Dev preview 6-digit OTP returned');

    const verifyRes = await fetch(`${baseUrl}/auth/verify-email-code`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail, code: otpJson.devPreviewCode }),
    });
    assert.strictEqual(verifyRes.status, 200);
    console.log('PASS: POST /api/auth/send-email-verification & verify-email-code');

    console.log('\nAll infrAksyon API smoke tests passed!');
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

runSmokeTest()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('SMOKE TEST FAILED:', err);
    process.exit(1);
  });
