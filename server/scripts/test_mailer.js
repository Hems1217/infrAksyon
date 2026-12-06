const assert = require('assert');
const http = require('http');
const { sendOtpEmail, isEmailDeliveryConfigured, resolveSender } = require('../src/utils/mailer');

async function run() {
  const savedEnv = { ...process.env };

  try {
    // 1. Unconfigured fallback
    delete process.env.BREVO_API_KEY;
    delete process.env.BREVO_SENDER_EMAIL;
    delete process.env.BREVO_SMTP_USER;
    delete process.env.BREVO_SMTP_KEY;
    delete process.env.SMTP_HOST;
    delete process.env.SMTP_USER;
    delete process.env.SMTP_PASS;
    process.env.SMTP_FROM = 'no-reply@infraksyon.local';

    assert.strictEqual(isEmailDeliveryConfigured(), false);
    assert.strictEqual(resolveSender().email, 'arvics.bigueja@gmail.com');

    const fallback = await sendOtpEmail({
      to: 'citizen@gmail.com',
      code: '246810',
      purpose: 'verify',
    });
    assert.strictEqual(fallback.delivered, false);
    assert.strictEqual(fallback.configured, false);
    assert.strictEqual(fallback.provider, 'dev-console');
    console.log('PASS: Unconfigured console fallback');

    // 2. Mock Brevo API HTTP 201 success & 401 failure
    let nextStatus = 201;
    let capturedRequest = null;

    const mockBrevo = http.createServer((req, res) => {
      let body = '';
      req.on('data', (chunk) => {
        body += chunk;
      });
      req.on('end', () => {
        capturedRequest = {
          method: req.method,
          headers: req.headers,
          body: JSON.parse(body || '{}'),
        };
        if (nextStatus >= 200 && nextStatus < 300) {
          res.writeHead(nextStatus, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ messageId: '<mock-brevo-123@brevo.com>' }));
        } else {
          res.writeHead(nextStatus, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ code: 'unauthorized', message: 'Key not found' }));
        }
      });
    });

    await new Promise((resolve) => mockBrevo.listen(0, '127.0.0.1', resolve));
    const { port } = mockBrevo.address();

    try {
      process.env.BREVO_API_URL = `http://127.0.0.1:${port}/v3/smtp/email`;
      process.env.BREVO_API_KEY = 'xkeysib-test-key';
      process.env.BREVO_SENDER_EMAIL = 'arvics.bigueja@gmail.com';
      process.env.BREVO_SENDER_NAME = 'infrAksyon Portal';

      assert.strictEqual(isEmailDeliveryConfigured(), true);
      const sent = await sendOtpEmail({
        to: 'resident.test@gmail.com',
        code: '654321',
        purpose: 'verify',
      });

      assert.strictEqual(sent.delivered, true);
      assert.strictEqual(sent.deliveredViaSmtp, true);
      assert.strictEqual(sent.configured, true);
      assert.strictEqual(sent.provider, 'brevo-api');
      assert.strictEqual(capturedRequest.method, 'POST');
      assert.strictEqual(capturedRequest.headers['api-key'], 'xkeysib-test-key');
      assert.strictEqual(capturedRequest.body.sender.email, 'arvics.bigueja@gmail.com');
      assert.strictEqual(capturedRequest.body.sender.name, 'infrAksyon Portal');
      assert.strictEqual(capturedRequest.body.to[0].email, 'resident.test@gmail.com');
      assert.ok(capturedRequest.body.subject.includes('654321'));
      assert.ok(capturedRequest.body.htmlContent.includes('654321'));
      console.log('PASS: Brevo API v3 OTP email payload & headers');

      nextStatus = 401;
      const failed = await sendOtpEmail({
        to: 'resident.test@gmail.com',
        code: '111222',
        purpose: 'reset',
      });
      assert.strictEqual(failed.delivered, false);
      assert.strictEqual(failed.configured, true);
      assert.ok(failed.error.includes('401'));
      console.log('PASS: Brevo API error handling when configured');
    } finally {
      await new Promise((resolve) => mockBrevo.close(resolve));
    }

    // 3. Mock Google Apps Script Gmail Web App relay
    delete process.env.BREVO_API_KEY;
    delete process.env.BREVO_API_URL;
    let capturedScriptReq = null;
    const mockGas = http.createServer((req, res) => {
      let body = '';
      req.on('data', (chunk) => {
        body += chunk;
      });
      req.on('end', () => {
        capturedScriptReq = JSON.parse(body || '{}');
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ ok: true }));
      });
    });

    await new Promise((resolve) => mockGas.listen(0, '127.0.0.1', resolve));
    const gasPort = mockGas.address().port;
    try {
      process.env.GMAIL_SCRIPT_URL = `http://127.0.0.1:${gasPort}/exec`;
      process.env.GMAIL_SCRIPT_SECRET = 'top-secret';
      assert.strictEqual(isEmailDeliveryConfigured(), true);
      const gasSent = await sendOtpEmail({
        to: 'anyuser@gmail.com',
        code: '789012',
        purpose: 'verify',
      });
      assert.strictEqual(gasSent.delivered, true);
      assert.strictEqual(gasSent.provider, 'gmail-apps-script');
      assert.strictEqual(capturedScriptReq.to, 'anyuser@gmail.com');
      assert.strictEqual(capturedScriptReq.secret, 'top-secret');
      assert.ok(capturedScriptReq.subject.includes('789012'));
      console.log('PASS: Gmail Apps Script HTTPS relay');
    } finally {
      await new Promise((resolve) => mockGas.close(resolve));
    }
  } finally {
    Object.keys(process.env).forEach((key) => {
      if (!(key in savedEnv)) delete process.env[key];
    });
    Object.assign(process.env, savedEnv);
  }
}

run()
  .then(() => {
    console.log('\nAll mailer unit tests passed!');
  })
  .catch((err) => {
    console.error('MAILER TEST FAILED:', err);
    process.exitCode = 1;
  });
