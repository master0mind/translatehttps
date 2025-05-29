# Integration Configuration Guide

## Open Web UI Integration

### Configure Open Web UI to use the proxy

1. **For outgoing webhooks from Open Web UI:**
   - Set webhook URL to: `http://localhost:8080/to-https/webhook/your-n8n-webhook-id`
   - This will proxy HTTP requests from Open Web UI to n8n's HTTPS webhook

2. **For incoming requests to Open Web UI:**
   - External services can call: `https://localhost:8443/to-http/api/your-endpoint`
   - This will proxy HTTPS requests to Open Web UI's HTTP server

### Example Open Web UI Configuration

```yaml
# In your Open Web UI configuration
webhooks:
  n8n_integration:
    url: "http://localhost:8080/to-https/webhook/abc123"
    method: "POST"
    headers:
      Content-Type: "application/json"
      Authorization: "Bearer your-token"
```

## n8n Integration

### Configure n8n to use the proxy

1. **For incoming webhooks to n8n:**
   - Use the proxy endpoint: `https://localhost:8443/to-https/webhook/your-webhook-id`
   - n8n will receive the request via HTTPS as required

2. **For outgoing requests from n8n:**
   - Configure n8n HTTP nodes to call: `https://localhost:8443/to-http/api/your-endpoint`
   - This will proxy HTTPS requests from n8n to HTTP services

### Example n8n Workflow Configuration

```json
{
  "nodes": [
    {
      "name": "Webhook",
      "type": "n8n-nodes-base.webhook",
      "typeVersion": 1,
      "position": [300, 300],
      "webhookId": "abc123",
      "parameters": {
        "path": "webhook/abc123",
        "httpMethod": "POST"
      }
    },
    {
      "name": "HTTP Request to Open Web UI",
      "type": "n8n-nodes-base.httpRequest",
      "typeVersion": 1,
      "position": [500, 300],
      "parameters": {
        "url": "https://localhost:8443/to-http/api/chat",
        "method": "POST",
        "headers": {
          "Content-Type": "application/json"
        },
        "options": {
          "allowUnauthorizedCerts": true
        }
      }
    }
  ]
}
```

## Complete Integration Flow

### Scenario 1: Open Web UI → n8n
```
Open Web UI (HTTP) 
    ↓ POST http://localhost:8080/to-https/webhook/abc123
Proxy Server (converts HTTP to HTTPS)
    ↓ POST https://localhost:5678/webhook/abc123
n8n (HTTPS)
```

### Scenario 2: n8n → Open Web UI
```
n8n (HTTPS)
    ↓ POST https://localhost:8443/to-http/api/chat
Proxy Server (converts HTTPS to HTTP)
    ↓ POST http://localhost:3000/api/chat
Open Web UI (HTTP)
```

## Security Considerations

1. **Development Environment:**
   - Self-signed certificates are acceptable
   - Configure clients to ignore certificate errors

2. **Production Environment:**
   - Use proper SSL certificates from a CA
   - Configure proper firewall rules
   - Use environment variables for sensitive data

## Troubleshooting

### Common Issues

1. **Certificate Errors:**
   ```bash
   # Regenerate certificates
   npm run generate-certs
   ```

2. **Port Conflicts:**
   - Change ports in `.env` file
   - Restart the proxy server

3. **Connection Refused:**
   - Verify target services are running
   - Check firewall settings
   - Verify target URLs in configuration

### Testing the Integration

```bash
# Test health check
curl http://localhost:8080/health

# Test HTTPS to HTTP proxy
curl -k -X POST https://localhost:8443/to-http/test \
  -H "Content-Type: application/json" \
  -d '{"test": "data"}'

# Test HTTP to HTTPS proxy
curl -X POST http://localhost:8080/to-https/webhook/test \
  -H "Content-Type: application/json" \
  -d '{"webhook": "data"}'
```
