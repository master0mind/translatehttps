# ✅ HTTPS-to-HTTP Proxy Setup Complete!

## Current Status

Your proxy server is now running and ready to bridge connections between:
- **Open Web UI** (HTTP only) 
- **n8n** (HTTPS webhooks only)

### Server Status:
- ✅ HTTP Proxy: `http://localhost:8080`
- ✅ HTTPS Proxy: `https://localhost:8443` 
- ✅ Health Check: `http://localhost:8080/health`

## n8n Certificate Integration

### Step 1: Add Your n8n Certificates

Place your n8n SSL certificates in the `certs/n8n/` folder:

```powershell
# Copy your n8n certificates (adjust paths as needed)
Copy-Item "path\to\your\n8n\certificate.pem" "certs\n8n\cert.pem"
Copy-Item "path\to\your\n8n\private.key" "certs\n8n\key.pem"
```

**Supported certificate names:**
- Certificate: `cert.pem`, `certificate.pem`, `server.crt`, `fullchain.pem`, `n8n.crt`, `tls.crt`
- Private Key: `key.pem`, `private.key`, `server.key`, `privkey.pem`, `n8n.key`, `tls.key`

### Step 2: Restart the Proxy

```powershell
# Stop current proxy
npm run stop

# Restart with your n8n certificates
npm start
```

You should see: `✓ Using n8n certificates from local n8n folder`

## Usage Examples

### Open Web UI → n8n Webhooks

Configure Open Web UI to send webhooks to:
```
http://localhost:8080/to-https/webhook/your-webhook-id
```

This converts HTTP requests from Open Web UI to HTTPS for n8n.

### n8n → Open Web UI API

Configure n8n HTTP nodes to call:
```
https://localhost:8443/to-http/api/your-endpoint
```

This converts HTTPS requests from n8n to HTTP for Open Web UI.

### Test the Proxy

```powershell
# Test health check
Invoke-RestMethod -Uri "http://localhost:8080/health"

# Test HTTPS to HTTP proxy
Invoke-RestMethod -Uri "https://localhost:8443/to-http/test" -Method POST -Body '{"test":"data"}' -ContentType "application/json" -SkipCertificateCheck

# Test HTTP to HTTPS proxy  
Invoke-RestMethod -Uri "http://localhost:8080/to-https/webhook/test" -Method POST -Body '{"webhook":"data"}' -ContentType "application/json"
```

## Available Scripts

```powershell
npm start              # Start the proxy server
npm run dev            # Start with auto-restart on changes  
npm run setup-n8n-certs # Interactive certificate setup
npm run generate-certs  # Generate new self-signed certificates
npm run test           # Run proxy tests
```

## Configuration

Edit `.env` file to customize:
```env
HTTPS_PORT=8443
HTTP_PORT=8080
TARGET_HTTP_URL=http://localhost:3000    # Open Web UI
TARGET_HTTPS_URL=https://localhost:5678  # n8n
```

## Next Steps

1. **Add your n8n certificates** to `certs/n8n/` folder
2. **Configure Open Web UI** to use `http://localhost:8080/to-https/...`
3. **Configure n8n** to use `https://localhost:8443/to-http/...` 
4. **Test the integration** with actual webhook calls

The proxy is now ready to handle secure communication between your services! 🚀
