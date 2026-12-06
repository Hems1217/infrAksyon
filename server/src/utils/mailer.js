const nodemailer = require('nodemailer');

let transporter = null;

function getTransporter() {
  if (transporter) return transporter;

  const host = process.env.SMTP_HOST;
  const user = process.env.SMTP_USER;
  const pass = process.env.SMTP_PASS;

  if (host && user && pass) {
    transporter = nodemailer.createTransport({
      host,
      port: Number(process.env.SMTP_PORT || 587),
      secure: Number(process.env.SMTP_PORT || 587) === 465,
      auth: { user, pass },
    });
  }
  return transporter;
}

async function sendOtpEmail({ to, code, purpose }) {
  const label =
    purpose === 'reset'
      ? 'Password Reset Verification Code'
      : 'Email Verification Code';

  console.log('\n==================================================');
  console.log(`[infrAksyon OTP] ${label}`);
  console.log(`Recipient : ${to}`);
  console.log(`6-Digit OTP: ${code}`);
  console.log('==================================================\n');

  const smtp = getTransporter();
  if (!smtp) {
    return { deliveredViaSmtp: false };
  }

  try {
    await smtp.sendMail({
      from: process.env.SMTP_FROM || 'no-reply@infraksyon.local',
      to,
      subject: `infrAksyon - ${label}: ${code}`,
      text: `Your infrAksyon 6-digit verification code is ${code}. It expires in 15 minutes.`,
      html: `
        <div style="font-family: Arial, sans-serif; max-width: 480px; margin: 0 auto; padding: 24px; border: 1px solid #E5E7EB; border-radius: 16px;">
          <h2 style="margin: 0 0 8px; color: #1F2937;">infr<span style="color: #FF5A1F;">Aksyon</span></h2>
          <p style="color: #6B7280; margin: 0 0 20px;">${label}</p>
          <div style="background: #F3F4F6; border-radius: 12px; padding: 18px; text-align: center; font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #FF5A1F;">
            ${code}
          </div>
          <p style="color: #6B7280; font-size: 13px; margin-top: 20px;">This code expires in 15 minutes. If you did not request this, please ignore this email.</p>
        </div>
      `,
    });
    return { deliveredViaSmtp: true };
  } catch (err) {
    console.warn('[infrAksyon Mailer] SMTP delivery failed, using console OTP fallback:', err.message);
    return { deliveredViaSmtp: false };
  }
}

module.exports = {
  sendOtpEmail,
};
