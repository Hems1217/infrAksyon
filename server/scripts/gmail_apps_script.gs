/**
 * Paste this script into https://script.google.com -> New project
 * Deploy -> New deployment -> Type: Web app
 * Execute as: Me | Who has access: Anyone
 * Copy the Web App URL into Railway Variable: GMAIL_SCRIPT_URL
 */
function doPost(e) {
  try {
    var data = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    var expectedSecret = PropertiesService.getScriptProperties().getProperty('SCRIPT_SECRET');
    if (expectedSecret && data.secret !== expectedSecret) {
      return jsonOutput({ ok: false, error: 'Unauthorized secret' });
    }
    if (!data.to || !data.subject) {
      return jsonOutput({ ok: false, error: 'Missing recipient or subject' });
    }

    MailApp.sendEmail({
      to: data.to,
      subject: data.subject,
      body: data.text || '',
      htmlBody: data.html || undefined,
      name: data.senderName || 'infrAksyon',
    });

    return jsonOutput({ ok: true });
  } catch (err) {
    return jsonOutput({ ok: false, error: err && err.message ? err.message : String(err) });
  }
}

function jsonOutput(payload) {
  return ContentService.createTextOutput(JSON.stringify(payload)).setMimeType(
    ContentService.MimeType.JSON
  );
}
