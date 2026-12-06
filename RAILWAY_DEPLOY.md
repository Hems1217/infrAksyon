# Deploying infrAksyon Backend & MySQL on Railway

## 1. Create Railway Project + MySQL Database
1. Sign in to [Railway](https://railway.app) and click **New Project -> Deploy from GitHub repo** (select your `infrAksyon` repository).
2. Add a **MySQL** database service in the same Railway project (`+ New -> Database -> Add MySQL`).
3. Click your backend service -> **Settings -> Source -> Root Directory** and set it to:
   ```
   server
   ```

## 2. Configure Environment Variables (Backend Service -> Variables)
Link or set the following variables in your Railway backend service:
- `MYSQL_URL`: `${{MySQL.MYSQL_URL}}` *(or link `MYSQLHOST`, `MYSQLPORT`, `MYSQLUSER`, `MYSQLPASSWORD`, `MYSQLDATABASE` directly from the Railway MySQL service)*
- `NODE_ENV`: `production`
- `JWT_SECRET`: `<generate-a-long-random-secret>`
- `CORS_ORIGIN`: `*`
- `ADMIN_EMAIL`: `admin@infraksyon.local` *(or your official admin email)*
- `ADMIN_PASSWORD`: `<strong-admin-password>`
- *(Optional SMTP)* `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM`

> Note: Railway automatically provides `PORT`, creates the `railway` database, and `server/src/config/db.js` automatically creates all required tables (`users`, `incidents`, `uploaded_images`, `alerts`, `notifications`, `email_verifications`, `password_resets`) on startup. Uploaded photos are persisted in MySQL `uploaded_images` so images are never lost across Railway redeploys.

## 3. Generate Public Domain & Verify
1. In your Railway backend service -> **Settings -> Networking -> Generate Domain** (for example `https://infraksyon-api.up.railway.app`).
2. Open `https://<your-railway-domain>/api/health` in a browser — you should see `"ok": true` and `"database": "connected"`.
3. Optionally run initial sample data once via Railway CLI (`railway run npm run seed`).

## 4. Point the Flutter App to Railway
Pass your Railway domain at build/run time using `--dart-define`:

```bash
flutter run --dart-define=API_BASE_URL=https://<your-railway-domain>/api
```

Or build release APK / Windows app:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<your-railway-domain>/api
flutter build windows --release --dart-define=API_BASE_URL=https://<your-railway-domain>/api
```
