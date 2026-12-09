const cors = require('cors');

// CORS configuration - Allow Flutter Web and all local ports
const corsOptions = {
  origin: true,  // Allow all origins (development only!)
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'Accept'],
  maxAge: 3600
};

module.exports = cors(corsOptions);
