const target = process.env.OUR_MONEY_API || 'http://localhost:5080';
module.exports = { '/api/**': { target }, '/health': { target } };
