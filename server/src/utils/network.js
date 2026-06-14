const os = require('os');

/**
 * Get the local IPv4 address from network interfaces
 * Returns the first non-internal IPv4 address (LAN IP)
 */
function getLocalIpv4() {
  const interfaces = os.networkInterfaces();
  
  for (const name of Object.keys(interfaces)) {
    for (const iface of interfaces[name]) {
      // Skip internal (loopback) and non-IPv4 addresses
      if (iface.family === 'IPv4' && !iface.internal) {
        return iface.address;
      }
    }
  }
  
  // Fallback to localhost if no LAN IP found
  return '127.0.0.1';
}

module.exports = {
  getLocalIpv4,
};
