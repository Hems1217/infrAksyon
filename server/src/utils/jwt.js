const jwt = require('jsonwebtoken');

const JWT_SECRET = process.env.JWT_SECRET || 'infraksyon_dev_secret_change_me_in_production';
const JWT_EXPIRES_IN = '7d';

function signToken(user) {
  return jwt.sign(
    {
      uid: user.id,
      email: user.email,
      role: user.role,
    },
    JWT_SECRET,
    { expiresIn: JWT_EXPIRES_IN }
  );
}

function verifyToken(token) {
  return jwt.verify(token, JWT_SECRET);
}

function sanitizeUser(row) {
  if (!row) return null;
  return {
    id: row.id,
    full_name: row.full_name,
    email: row.email,
    phone: row.phone,
    age: row.age ?? null,
    barangay: row.barangay,
    address: row.address,
    id_type: row.id_type,
    id_photo_url: row.id_photo_url,
    selfie_url: row.selfie_url,
    status: row.status,
    role: row.role,
    created_at: row.created_at,
  };
}

module.exports = {
  signToken,
  verifyToken,
  sanitizeUser,
};
