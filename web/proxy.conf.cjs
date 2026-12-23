const target = process.env.OUR_MONEY_API || 'http://localhost:5080';
const proxy = { target, changeOrigin: true };
module.exports = { '/api/**': proxy, '/health': proxy };
