# HTTPS-to-HTTP Proxy Middleware

A Node.js middleware component that provides bidirectional proxying between HTTPS and HTTP endpoints. This solution is designed to bridge the gap between services that only support HTTP (like Open Web UI) and services that require HTTPS (like n8n webhooks).

## Features

- **Bidirectional Proxy**: Supports both HTTPS-to-HTTP and HTTP-to-HTTPS proxying
- **SSL Certificate Handling**: Automatic self-signed certificate generation for development
- **All HTTP Methods**: Supports GET, POST, PUT, DELETE, PATCH, and OPTIONS
- **Security Features**: CORS support, helmet middleware, and proper header handling
- **Error Handling**: Comprehensive error handling for certificate issues and connection failures
- **Configurable**: Environment-based configuration for easy deployment
- **Cross-Platform**: Works on Windows, macOS, and Linux

## Installation

1. Clone or download this project
2. Install dependencies:
   ```bash
   npm install
   ```

3. Generate SSL certificates (optional - will be auto-generated if missing):
   ```bash
   # On Windows
   npm run generate-certs
   
   # On Unix-like systems
   chmod +x generate-certs.sh
   ./generate-certs.sh
   ```

## Configuration

Copy `.env.example` to `.env` and modify as needed:

```env
# Server Ports
HTTPS_PORT=8443
HTTP_PORT=8080

# Target URLs
TARGET_HTTP_URL=http://localhost:3000    # Open Web UI
TARGET_HTTPS_URL=https://localhost:5678  # n8n

# SSL Certificate Paths
CERT_PATH=./certs/cert.pem
KEY_PATH=./certs/key.pem
```

## Usage

### Start the Server

```bash
# Production
npm start

# Development (auto-restart on changes)
npm run dev
```

The proxy will start two servers:
- HTTP server on port 8080 (configurable)
- HTTPS server on port 8443 (configurable)

### Proxy Endpoints

#### 1. Explicit Path-Based Proxying

- **To HTTP**: Send requests to `/to-http/*` to proxy to the HTTP target
  ```
  POST https://localhost:8443/to-http/api/webhook
  → proxied to → POST http://localhost:3000/api/webhook
  ```

- **To HTTPS**: Send requests to `/to-https/*` to proxy to the HTTPS target
  ```
  POST http://localhost:8080/to-https/webhook/test
  → proxied to → POST https://localhost:5678/webhook/test
  ```

#### 2. Header-Based Proxying

Add the `x-force-https: true` header or `?forceHttps=true` query parameter to force HTTPS proxying:

```bash
# Force HTTPS proxy with header
curl -H "x-force-https: true" http://localhost:8080/api/data

# Force HTTPS proxy with query parameter
curl http://localhost:8080/api/data?forceHttps=true
```

### Health Check

Check if the proxy is running:
```bash
curl http://localhost:8080/health
```

## Use Cases

### Open Web UI ↔ n8n Integration

1. **Open Web UI → n8n**: Configure Open Web UI to send webhooks to:
   ```
   http://localhost:8080/to-https/webhook/your-webhook-id
   ```

2. **n8n → Open Web UI**: Configure n8n webhooks to call:
   ```
   https://localhost:8443/to-http/api/your-endpoint
   ```

## SSL Certificates

### Development
The proxy automatically generates self-signed certificates for development. These will trigger browser warnings but work for testing.

### Production
For production use, replace the generated certificates with proper SSL certificates from a trusted Certificate Authority:

1. Obtain certificates from a CA (Let's Encrypt, etc.)
2. Replace `certs/cert.pem` and `certs/key.pem`
3. Restart the proxy

## Security Considerations

- **Self-Signed Certificates**: Only suitable for development
- **CORS**: Configured to allow all origins in development
- **Headers**: Sensitive headers are properly filtered
- **Timeouts**: 30-second timeout on proxy requests
- **Error Handling**: Detailed errors in development, generic in production

## Troubleshooting

### Certificate Issues
```bash
# Regenerate certificates
rm -rf certs/
npm run generate-certs
```

### Connection Refused
- Check target URLs in configuration
- Verify target services are running
- Check firewall settings

### CORS Issues
- The proxy includes CORS headers by default
- For production, configure specific origins in the CORS middleware

## API Reference

### Request Headers
- `x-force-https`: Force proxying to HTTPS target
- `x-forwarded-for`: Original client IP (added automatically)
- `x-forwarded-proto`: Original protocol (added automatically)
- `x-forwarded-host`: Original host (added automatically)

### Response Headers
All headers from the target server are forwarded to the client.

### Status Codes
- `200-299`: Success responses from target server
- `502`: Bad Gateway - Target server unreachable
- `504`: Gateway Timeout - Target server timeout

## Development

### Project Structure
```
├── server.js              # Main proxy server
├── package.json           # Dependencies and scripts
├── .env.example           # Environment configuration template
├── generate-certs.sh      # Unix certificate generation
├── generate-certs.ps1     # Windows certificate generation
├── certs/                 # SSL certificates (auto-generated)
└── .github/
    └── copilot-instructions.md
```

### Contributing
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test with both HTTP and HTTPS targets
5. Submit a pull request

## License

ISC License - see package.json for details.
