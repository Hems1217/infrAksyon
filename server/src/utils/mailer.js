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
 * Resolves the sender identity for Brevo API, Gmail Web App, and SMTP delivery.
 */
function resolveSender() {
  const defaultName = (process.env.BREVO_SENDER_NAME || '').trim() || 'infrAksyon';
  const candidates = [
    process.env.BREVO_SENDER_EMAIL,
    process.env.MAIL_FROM,
    process.env.SMTP_FROM,
    process.env.SMTP_USER,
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
  const cacheKey = `${smtpConfig.host}:${smtpConfig.port}:${smtpConfig.user}:${smtpConfig.pass.slice(-4)}`;
  if (cachedTransporter && cachedTransporterKey === cacheKey) {
    return cachedTransporter;
  }

  cachedTransporterKey = cacheKey;
  cachedTransporter = nodemailer.createTransport({
    host: smtpConfig.host,
    port: smtpConfig.port,
    secure: smtpConfig.secure,
    auth: { user: smtpConfig.user, pass: smtpConfig.pass },
    connectionTimeout: 6000,
    greetingTimeout: 6000,
    socketTimeout: 8000,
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
    signal: AbortSignal.timeout(10000),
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

/**
 * Normalizes and validates a Google Apps Script Web App URL.
 */
function normalizeGmailScriptUrl(rawUrl) {
  let url = String(rawUrl || '').trim();
  if (!url) return '';

  // Remove accidental multi-account path segment (/macros/u/1/s/ -> /macros/s/)
  url = url.replace(/\/macros\/u\/\d+\/s\//i, '/macros/s/');
  return url;
}

/**
 * Sends an email via a Google Apps Script Web App deployed on a Gmail account over HTTPS.
 */
async function sendViaGmailScript({ scriptUrl, secret, sender, to, subject, text, html }) {
  const normalizedUrl = normalizeGmailScriptUrl(scriptUrl);
  if (/\/edit(\?.*)?$/i.test(normalizedUrl) || /\/home\/projects\//i.test(normalizedUrl)) {
    throw new Error(
      'GMAIL_SCRIPT_URL is the Apps Script editor link (/edit). Click Deploy -> New deployment -> Web app (Who has access: Anyone) and paste the Web app URL ending in /exec.'
    );
  }
  if (/\/dev(\?.*)?$/i.test(normalizedUrl)) {
    throw new Error(
      'GMAIL_SCRIPT_URL ends in /dev (test URL). Deploy as a Web app and paste the public URL ending in /exec.'
    );
  }

  const response = await fetch(normalizedUrl, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      accept: 'application/json',
    },
    body: JSON.stringify({
      secret: secret || undefined,
      senderName: sender.name,
      to,
      subject,
      text,
      html,
    }),
    redirect: 'follow',
    signal: AbortSignal.timeout(12000),
  });

  const bodyText = await response.text();
  let parsed = null;
  try {
    parsed = bodyText ? JSON.parse(bodyText) : null;
  } catch (_) {
    parsed = null;
  }

  const looksLikeHtml = /<!doctype|<html/i.test(bodyText);

  if (!response.ok) {
    if (response.status === 404 || looksLikeHtml) {
      throw new Error(
        `Gmail Web App error (${response.status}): Make sure GMAIL_SCRIPT_URL in Railway is the exact Web app URL ending in /exec (Deploy -> New deployment -> Web app -> Who has access: Anyone).`
      );
    }
    throw new Error(
      `Gmail Web App error (${response.status}): ${parsed?.error || bodyText.slice(0, 140)}`
    );
  }

  if (!parsed || parsed.ok !== true) {
    throw new Error(
      looksLikeHtml
        ? "Gmail Web App returned a sign-in page — redeploy it with 'Who has access: Anyone'."
        : `Gmail Web App rejected request: ${parsed?.error || bodyText.slice(0, 140)}`
    );
  }

  return {
    delivered: true,
    deliveredViaSmtp: true,
    configured: true,
    provider: 'gmail-apps-script',
    messageId: null,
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
  return Boolean(
    (process.env.BREVO_API_KEY || '').trim() ||
      (process.env.GMAIL_SCRIPT_URL || '').trim() ||
      getSmtpConfig()
  );
}

function formatDeliveryFailureMessage(errors) {
  const joined = errors.join(' | ');
  if (/timeout|etimedout|econnrefused|ehostunreach/i.test(joined)) {
    return 'Outbound SMTP port (465/587) is blocked or timed out on this server. Set GMAIL_SCRIPT_URL (Gmail HTTPS Web App) or BREVO_API_KEY in Railway Variables to send OTPs over HTTPS.';
  }
  return joined || 'Email delivery failed.';
}

/**
 * Sends a 6-digit OTP email using HTTPS providers first (Brevo API, Gmail Apps Script),
 * then SMTP with short timeouts, or local console fallback when unconfigured.
 */
async function sendOtpEmail({ to, code, purpose }) {
  const { label, subject, text, html } = buildOtpEmailContent({ code, purpose });
  const sender = resolveSender();
  const brevoApiKey = (process.env.BREVO_API_KEY || '').trim();
  const gmailScriptUrl = (process.env.GMAIL_SCRIPT_URL || '').trim();
  const gmailScriptSecret = (process.env.GMAIL_SCRIPT_SECRET || '').trim();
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

  if (gmailScriptUrl) {
    try {
      const result = await sendViaGmailScript({
        scriptUrl: gmailScriptUrl,
        secret: gmailScriptSecret,
        sender,
        to,
        subject,
        text,
        html,
      });
      console.log(`[infrAksyon Mailer] Sent ${label} to ${to} via Gmail Apps Script.`);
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

  if (brevoApiKey || gmailScriptUrl || smtpConfig) {
    return {
      delivered: false,
      deliveredViaSmtp: false,
      configured: true,
      provider: brevoApiKey
        ? 'brevo-api'
        : gmailScriptUrl
          ? 'gmail-apps-script'
          : 'smtp',
      error: formatDeliveryFailureMessage(errors),
    };
  }

  console.log('\n==================================================');
  console.log(`[infrAksyon OTP] ${label} (no email provider configured)`);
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
