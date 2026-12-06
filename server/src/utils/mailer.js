const nodemailer = require('nodemailer');

const DEFAULT_BREVO_API_URL = 'https://api.brevo.com/v3/smtp/email';
const DEFAULT_BREVO_SMTP_HOST = 'smtp-relay.brevo.com';

let cachedTransporterKey = null;
let cachedTransporter = null;

/**
 * Parses an email address or "Display Name <email@example.com>" string.
 */
function parseAddress(rawValue, fallbackName = 'infrAksyon') {
  const value = String(rawValue || '').trim();
  if (!value) return null;

  const angleMatch = value.match(/^(.*)<([^<>]+)>$/);
  if (angleMatch) {
    const name = angleMatch[1].trim().replace(/^["']|["']$/g, '') || fallbackName;
    const email = angleMatch[2].trim();
    return email ? { name, email } : null;
  }

  return { name: fallbackName, email: value };
}

function isLocalPlaceholderEmail(email) {
  return !email || email.toLowerCase().endsWith('.local');
}

/**
 * Resolves the sender identity for Brevo API and SMTP delivery.
 */
function resolveSender() {
  const defaultName = (process.env.BREVO_SENDER_NAME || '').trim() || 'infrAksyon';
  const candidates = [
    process.env.BREVO_SENDER_EMAIL,
    process.env.MAIL_FROM,
    process.env.SMTP_FROM,
  ];

  for (const candidate of candidates) {
    const parsed = parseAddress(candidate, defaultName);
    if (parsed && !isLocalPlaceholderEmail(parsed.email)) {
      return {
        name: (process.env.BREVO_SENDER_NAME || '').trim() || parsed.name || defaultName,
        email: parsed.email,
      };
    }
  }

  const fallbackEmail =
    (process.env.ADMIN_EMAIL || '').trim() || 'arvics.bigueja@gmail.com';
  return { name: defaultName, email: fallbackEmail };
}

function getSmtpConfig() {
  const user = (process.env.BREVO_SMTP_USER || process.env.SMTP_USER || '').trim();
  const pass = (process.env.BREVO_SMTP_KEY || process.env.SMTP_PASS || '').trim();
  const explicitHost = (process.env.SMTP_HOST || '').trim();
  const usesBrevoSmtp =
    Boolean(process.env.BREVO_SMTP_USER || process.env.BREVO_SMTP_KEY) ||
    pass.startsWith('xsmtpsib-');
  const host = explicitHost || (usesBrevoSmtp ? DEFAULT_BREVO_SMTP_HOST : '');
  const port = Number(process.env.SMTP_PORT || 587);

  if (!host || !user || !pass) return null;
  return { host, port, secure: port === 465, user, pass, usesBrevoSmtp };
}

function getTransporter(smtpConfig) {
  if (!smtpConfig) return null;
  const cacheKey = `${smtpConfig.host}:${smtpConfig.port}:${smtpConfig.user}`;
  if (cachedTransporter && cachedTransporterKey === cacheKey) {
    return cachedTransporter;
  }

  cachedTransporterKey = cacheKey;
  cachedTransporter = nodemailer.createTransport({
    host: smtpConfig.host,
    port: smtpConfig.port,
    secure: smtpConfig.secure,
    auth: { user: smtpConfig.user, pass: smtpConfig.pass },
  });
  return cachedTransporter;
}

function buildOtpEmailContent({ code, purpose }) {
  const isReset = purpose === 'reset';
  const label = isReset ? 'Password Reset Verification Code' : 'Email Verification Code';
  const actionNote = isReset
    ? 'Use this 6-digit code in infrAksyon to reset your password.'
    : 'Use this 6-digit code in infrAksyon to verify your email and continue registration.';

  return {
    label,
    subject: `infrAksyon - ${label}: ${code}`,
    text: `${actionNote}\n\nYour 6-digit verification code is: ${code}\n\nThis code expires in 15 minutes.`,
    html: `
      <div style="font-family: Arial, sans-serif; max-width: 480px; margin: 0 auto; padding: 24px; border: 1px solid #E5E7EB; border-radius: 16px; background: #FFFFFF;">
        <h2 style="margin: 0 0 8px; color: #1F2937;">infr<span style="color: #FF5A1F;">Aksyon</span></h2>
        <p style="color: #374151; font-weight: 600; margin: 0 0 8px;">${label}</p>
        <p style="color: #6B7280; font-size: 14px; line-height: 1.5; margin: 0 0 20px;">${actionNote}</p>
        <div style="background: #F3F4F6; border-radius: 12px; padding: 18px; text-align: center; font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #FF5A1F;">
          ${code}
        </div>
        <p style="color: #6B7280; font-size: 13px; margin-top: 20px;">This code expires in 15 minutes. If you did not request this, please ignore this email.</p>
      </div>
    `,
  };
}

/**
 * Sends a transactional email through Brevo's HTTP v3 API over HTTPS.
 */
async function sendViaBrevoApi({ apiKey, sender, to, subject, text, html }) {
  const endpoint = (process.env.BREVO_API_URL || '').trim() || DEFAULT_BREVO_API_URL;
  const response = await fetch(endpoint, {
    method: 'POST',
    headers: {
      accept: 'application/json',
      'content-type': 'application/json',
      'api-key': apiKey,
    },
    body: JSON.stringify({
      sender,
      to: [{ email: to }],
      subject,
      textContent: text,
      htmlContent: html,
    }),
    signal: AbortSignal.timeout(15000),
  });

  const bodyText = await response.text();
  let parsedBody = null;
  try {
    parsedBody = bodyText ? JSON.parse(bodyText) : null;
  } catch (_) {
    parsedBody = null;
  }

  if (!response.ok) {
    const detail = parsedBody?.message || parsedBody?.code || bodyText || `HTTP ${response.status}`;
    throw new Error(`Brevo API error (${response.status}): ${detail}`);
  }

  return {
    delivered: true,
    deliveredViaSmtp: true,
    configured: true,
    provider: 'brevo-api',
    messageId: parsedBody?.messageId || null,
  };
}

async function sendViaSmtp({ smtpConfig, sender, to, subject, text, html }) {
  const smtp = getTransporter(smtpConfig);
  const info = await smtp.sendMail({
    from: `"${sender.name}" <${sender.email}>`,
    to,
    subject,
    text,
    html,
  });

  return {
    delivered: true,
    deliveredViaSmtp: true,
    configured: true,
    provider: smtpConfig.usesBrevoSmtp ? 'brevo-smtp' : 'smtp',
    messageId: info?.messageId || null,
  };
}

function isEmailDeliveryConfigured() {
  return Boolean((process.env.BREVO_API_KEY || '').trim() || getSmtpConfig());
}

/**
 * Sends a 6-digit OTP email using Brevo HTTP API first, then SMTP if configured.
 * Falls back to local console OTP logging only when no provider is configured.
 */
async function sendOtpEmail({ to, code, purpose }) {
  const { label, subject, text, html } = buildOtpEmailContent({ code, purpose });
  const sender = resolveSender();
  const brevoApiKey = (process.env.BREVO_API_KEY || '').trim();
  const smtpConfig = getSmtpConfig();

  const errors = [];

  if (brevoApiKey) {
    try {
      const result = await sendViaBrevoApi({
        apiKey: brevoApiKey,
        sender,
        to,
        subject,
        text,
        html,
      });
      console.log(`[infrAksyon Mailer] Sent ${label} to ${to} via Brevo API.`);
      return result;
    } catch (err) {
      console.error('[infrAksyon Mailer]', err.message);
      errors.push(err.message);
    }
  }

  if (smtpConfig) {
    try {
      const result = await sendViaSmtp({
        smtpConfig,
        sender,
        to,
        subject,
        text,
        html,
      });
      console.log(`[infrAksyon Mailer] Sent ${label} to ${to} via ${result.provider}.`);
      return result;
    } catch (err) {
      console.error('[infrAksyon Mailer] SMTP delivery failed:', err.message);
      errors.push(err.message);
    }
  }

  if (brevoApiKey || smtpConfig) {
    return {
      delivered: false,
      deliveredViaSmtp: false,
      configured: true,
      provider: brevoApiKey ? 'brevo-api' : 'smtp',
      error: errors.join(' | '),
    };
  }

  console.log('\n==================================================');
  console.log(`[infrAksyon OTP] ${label} (no Brevo/SMTP configured)`);
  console.log(`Recipient : ${to}`);
  console.log(`6-Digit OTP: ${code}`);
  console.log('==================================================\n');

  return {
    delivered: false,
    deliveredViaSmtp: false,
    configured: false,
    provider: 'dev-console',
  };
}

module.exports = {
  sendOtpEmail,
  isEmailDeliveryConfigured,
  resolveSender,
};
