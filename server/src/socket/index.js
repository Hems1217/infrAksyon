const { Server } = require('socket.io');
const { verifyToken } = require('../utils/jwt');

let io = null;

function initSocket(httpServer) {
  io = new Server(httpServer, {
    cors: {
      origin: process.env.CORS_ORIGIN || '*',
      methods: ['GET', 'POST', 'PATCH', 'PUT', 'DELETE'],
    },
  });

  io.use((socket, next) => {
    try {
      const authToken =
        socket.handshake.auth?.token ||
        (socket.handshake.headers?.authorization || '').replace(/^Bearer\s+/i, '');

      if (!authToken) {
        return next(new Error('Authentication error: token missing'));
      }

      const decoded = verifyToken(authToken);
      socket.user = decoded;
      return next();
    } catch (err) {
      return next(new Error('Authentication error: invalid token'));
    }
  });

  io.on('connection', (socket) => {
    const uid = socket.user.uid;
    socket.join(`user:${uid}`);
    socket.emit('socket:ready', { uid, room: `user:${uid}` });

    socket.on('disconnect', () => {});
  });

  return io;
}

function getIO() {
  return io;
}

function emitToUser(uid, event, payload) {
  if (!io || !uid) return;
  io.to(`user:${uid}`).emit(event, payload);
}

function broadcast(event, payload) {
  if (!io) return;
  io.emit(event, payload);
}

module.exports = {
  initSocket,
  getIO,
  emitToUser,
  broadcast,
};
