# infrAksyon

Community Infrastructure Reporting Portal built with **Flutter**, **Node.js + Express + Socket.IO**, and **XAMPP MySQL**.

## 1. Start XAMPP MySQL
1. Open **XAMPP Control Panel**.
2. Start **MySQL** (and **Apache** if you want phpMyAdmin at `http://localhost/phpmyadmin`).
3. Default MySQL settings in `server/.env` are already configured for XAMPP:
   - Host: `127.0.0.1`
   - Port: `3306`
   - User: `root`
   - Password: *(empty)*
   - Database: `infraksyon` *(auto-created on startup)*

## 2. Start the Node.js Backend (`server/`)
```powershell
cd c:\infrAksyon\server
npm install
npm run seed
npm start
```

- Health Check: `http://localhost:4000/api/health`
- Seeded Citizen Test Account:
  - **Email:** `test@infraksyon.local`
  - **Password:** `Password123!`

## 3. Run the Flutter App (`lib/`)
From `c:\infrAksyon`:
```powershell
flutter pub get
flutter run
```

### Local Networking Modes (`lib/core/api_config.dart`)
- **Web / Windows / iOS Simulator:** `http://localhost:4000/api`
- **Android Emulator:** `http://10.0.2.2:4000/api`
- **Physical Phone on Wi-Fi:**
  ```powershell
  flutter run --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:4000/api
  ```
