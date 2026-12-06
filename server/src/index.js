require('dotenv').config();

const http = require('http');
const { initDatabase, dbConfig } = require('./config/db');
const { createApp } = require('./app');
const { initSocket } = require('./socket');

const PORT = Number(process.env.PORT || 4000);

async function bootstrap() {
  try {
    await initDatabase();
    console.log(
      `[infrAksyon DB] MySQL database "${dbConfig.database}" verified on ${dbConfig.host}:${dbConfig.port}.`
    );

    const app = createApp();
    const server = http.createServer(app);
    initSocket(server);

    server.listen(PORT, '0.0.0.0', () => {
      console.log(`[infrAksyon Server] Listening on 0.0.0.0:${PORT}`);
      console.log(`[infrAksyon Health] /api/health`);
    });

    const shutdown = () => {
      console.log('[infrAksyon Server] Shutting down gracefully...');
      server.close(() => process.exit(0));
    };
    process.on('SIGTERM', shutdown);
    process.on('SIGINT', shutdown);
  } catch (err) {
    console.error('[infrAksyon Startup Failed]', err.message);
    console.error(
      `Check MySQL connection (${dbConfig.host}:${dbConfig.port}/${dbConfig.database}) or Railway MYSQL_URL/MYSQLHOST variables.`
    );
    process.exit(1);
  }
}

bootstrap();
