require('dotenv').config();
const http = require('http');
const path = require('path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { Server } = require('socket.io');

const { testConnection } = require('./config/db');
const { authRouter } = require('./modules/auth/auth.routes');
const { usersRouter } = require('./modules/users/users.routes');
const { friendsRouter } = require('./modules/friends/friends.routes');
const { safetyRouter } = require('./modules/safety/safety.routes');
const { chatRouter } = require('./modules/chat/chat.routes');
const { notificationsRouter } = require('./modules/notifications/notifications.routes');
const { roomsRouter } = require('./modules/rooms/rooms.routes');
const { gamesRouter } = require('./modules/games/games.routes');
const { economyRouter } = require('./modules/economy/economy.routes');
const { momentsRouter } = require('./modules/moments/moments.routes');
const { setupSockets } = require('./sockets/socket');

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
  cors: {
    origin: '*',
    methods: ['GET', 'POST', 'PUT', 'DELETE'],
  },
});

app.set('io', io);
setupSockets(io);

// Core security & parsing middleware
app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors());
app.use(express.json({ limit: '6mb' }));
app.use('/uploads', express.static(path.join(__dirname, '..', 'uploads')));
app.use(
  rateLimit({
    windowMs: 60 * 1000,
    max: 120,
    standardHeaders: true,
    legacyHeaders: false,
  })
);

// API Routes
app.use('/api/auth', authRouter);
app.use('/api/users', usersRouter);
app.use('/api/friends', friendsRouter);
app.use('/api/safety', safetyRouter);
app.use('/api/chat', chatRouter);
app.use('/api/notifications', notificationsRouter);
app.use('/api/rooms', roomsRouter);
app.use('/api/games', gamesRouter);
app.use('/api/economy', economyRouter);
app.use('/api/moments', momentsRouter);

// Health check endpoint (verifies API + PostgreSQL)
app.get('/health', async (_req, res) => {
  try {
    await testConnection();
    res.status(200).json({
      status: 'ok',
      service: 'playzone-backend',
      database: 'connected',
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    res.status(503).json({
      status: 'error',
      service: 'playzone-backend',
      database: 'disconnected',
      message: error.message,
    });
  }
});

const PORT = Number(process.env.PORT) || 4000;

server.listen(PORT, '0.0.0.0', () => {
  console.log(`PlayZone backend running on http://0.0.0.0:${PORT}`);
});
