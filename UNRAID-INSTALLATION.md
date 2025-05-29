# HTTPS-to-HTTP Proxy - Unraid Installation Guide

## 📋 Overview

This guide explains how to install and configure the HTTPS-to-HTTP Proxy on Unraid using the provided Docker template. The proxy bridges communication between Open Web UI (HTTP only) and n8n (HTTPS webhooks only).

## 🚀 Quick Installation

### Method 1: Community Applications (Recommended)

1. **Install Community Applications Plugin** (if not already installed)
   - Go to **Apps** tab in Unraid
   - Install "Community Applications" plugin

2. **Search and Install**
   - Go to **Apps** → **Community Applications**
   - Search for "HTTPS-to-HTTP Proxy"
   - Click **Install**

### Method 2: Manual Template Installation

1. **Add Template URL**
   - Go to **Docker** tab in Unraid
   - Click **Add Container**
   - In **Template**, enter:
     ```
     https://raw.githubusercontent.com/your-username/https-to-http-proxy/main/unraid-template.xml
     ```

2. **Configure and Install**
   - Fill in the configuration parameters
   - Click **Apply**

### Method 3: Manual Docker Installation

1. **Go to Docker Tab**
   - Click **Add Container**
   - Switch to **Advanced View**

2. **Basic Configuration**
   ```
   Repository: https-to-http-proxy:latest
   Name: HTTPS-to-HTTP-Proxy
   Network Type: Bridge
   ```

3. **Port Configuration**
   ```
   Container Port: 8080  →  Host Port: 8080  (HTTP)
   Container Port: 8443  →  Host Port: 8443  (HTTPS)
   ```

4. **Volume Configuration**
   ```
   Container Path: /app/certs
   Host Path: /mnt/user/appdata/https-to-http-proxy/certs
   Access Mode: Read/Write
   ```

## ⚙️ Configuration Parameters

### Required Settings

| Parameter | Default Value | Description |
|-----------|---------------|-------------|
| **HTTP Port** | `8080` | Port for HTTP proxy connections |
| **HTTPS Port** | `8443` | Port for HTTPS proxy connections |
| **Certificate Storage** | `/mnt/user/appdata/https-to-http-proxy/certs` | Persistent storage for SSL certificates |
| **HTTP Target URL** | `http://192.168.1.100:3000` | Target HTTP server (Open Web UI) |
| **HTTPS Target URL** | `https://192.168.1.100:5678` | Target HTTPS server (n8n) |

### Network Configuration

**Important**: Update the target URLs to match your actual server IPs:

- **Open Web UI**: Change `192.168.1.100:3000` to your Open Web UI server IP and port
- **n8n**: Change `192.168.1.100:5678` to your n8n server IP and port

### Advanced Settings

| Parameter | Default | Description |
|-----------|---------|-------------|
| **Node Environment** | `production` | Runtime environment |
| **Proxy Timeout** | `30000` | Request timeout (milliseconds) |
| **Max Body Size** | `50mb` | Maximum request body size |
| **Log Level** | `info` | Logging verbosity |
| **Auto Generate Certs** | `true` | Generate SSL certificates automatically |

## 🔐 SSL Certificate Management

### Option 1: Auto-Generated Certificates (Default)

The container will automatically generate self-signed SSL certificates on first run. These are stored in the persistent volume and reused on container restarts.

### Option 2: Use n8n Certificates

If you have existing n8n certificates:

1. **Copy certificates to Unraid**
   ```bash
   # Place your certificates in:
   /mnt/user/appdata/https-to-http-proxy/certs/n8n/
   
   # Files needed:
   cert.pem (or certificate.crt, fullchain.pem)
   key.pem (or private.key, privkey.pem)
   ```

2. **Configure n8n certificate mount** (optional)
   ```
   Container Path: /app/certs/n8n
   Host Path: /path/to/your/n8n/certs
   Access Mode: Read Only
   ```

### Option 3: Custom Certificates

1. **Place certificates in appdata**
   ```bash
   /mnt/user/appdata/https-to-http-proxy/certs/
   ├── cert.pem
   └── key.pem
   ```

2. **Restart container** to use new certificates

## 🌐 Network Setup Examples

### Example 1: All Services on Same Server

```yaml
HTTP Target URL: http://192.168.1.50:3000   # Open Web UI
HTTPS Target URL: https://192.168.1.50:5678 # n8n
```

### Example 2: Services on Different Servers

```yaml
HTTP Target URL: http://192.168.1.50:3000   # Open Web UI server
HTTPS Target URL: https://192.168.1.51:5678 # n8n server
```

### Example 3: Using Docker Container Names (Same Network)

```yaml
HTTP Target URL: http://openwebui:8080
HTTPS Target URL: https://n8n:5678
```

## 🔗 Integration Configuration

### Configure Open Web UI

Point Open Web UI to send requests via the proxy:
```
Webhook URL: http://your-unraid-ip:8080/to-https/webhook/your-endpoint
```

### Configure n8n

Set n8n webhook URLs to use the proxy:
```
Webhook URL: https://your-unraid-ip:8443/to-http/your-endpoint
```

## 🏥 Health Monitoring

### Health Check URL
```
http://your-unraid-ip:8080/health
```

### Expected Response
```json
{
  "status": "healthy",
  "timestamp": "2025-05-29T12:00:00.000Z",
  "proxy": "HTTPS-to-HTTP middleware active",
  "config": {
    "httpPort": 8080,
    "httpsPort": 8443,
    "targetHttpUrl": "http://192.168.1.100:3000",
    "targetHttpsUrl": "https://192.168.1.100:5678"
  }
}
```

## 📊 Monitoring in Unraid

### Container Logs

1. **Go to Docker tab**
2. **Click on container name**
3. **Click "Logs"** to view real-time logs

### Resource Usage

1. **Go to Dashboard**
2. **View Docker containers section**
3. **Monitor CPU/Memory usage**

## 🛠️ Troubleshooting

### Common Issues

1. **Port Conflicts**
   ```bash
   # Check if ports are in use
   netstat -tulpn | grep :8080
   netstat -tulpn | grep :8443
   ```

2. **Certificate Errors**
   ```bash
   # Check certificate directory
   ls -la /mnt/user/appdata/https-to-http-proxy/certs/
   
   # Regenerate certificates
   rm /mnt/user/appdata/https-to-http-proxy/certs/*
   # Restart container
   ```

3. **Network Connectivity**
   ```bash
   # Test from Unraid console
   curl http://192.168.1.100:3000  # Test Open Web UI
   curl -k https://192.168.1.100:5678  # Test n8n
   ```

### Log Analysis

Common log messages and meanings:

- `✓ HTTP proxy server running on port 8080` - HTTP server started
- `✓ HTTPS proxy server running on port 8443` - HTTPS server started
- `Using certificates: /app/certs/cert.pem` - Certificate location
- `Proxying to HTTP: GET http://...` - Successful HTTP proxy request
- `Proxying to HTTPS: POST https://...` - Successful HTTPS proxy request

### Container Shell Access

1. **Go to Docker tab**
2. **Click container name**
3. **Click "Console"**
4. **Run diagnostic commands**:
   ```bash
   # Check certificate files
   ls -la /app/certs/
   
   # Test internal connectivity
   curl http://localhost:8080/health
   
   # Check environment variables
   env | grep TARGET
   ```

## 🔧 Advanced Configuration

### Custom Environment Variables

Add additional environment variables in the template:

```yaml
# Custom timeout
PROXY_TIMEOUT=60000

# Debug logging
LOG_LEVEL=debug

# Custom certificate paths
CERT_PATH=/app/certs/custom-cert.pem
KEY_PATH=/app/certs/custom-key.pem
```

### Multiple Proxy Instances

To run multiple proxy instances:

1. **Create separate containers** with different names
2. **Use different host ports** (e.g., 8081/8444, 8082/8445)
3. **Use separate appdata directories**
4. **Configure different target URLs**

## 📚 Usage Examples

### Proxy Routes

Once running, use these endpoints:

```bash
# Route HTTP requests to HTTPS backend
curl http://unraid-ip:8080/to-https/api/endpoint

# Route HTTPS requests to HTTP backend
curl -k https://unraid-ip:8443/to-http/api/endpoint

# Health check
curl http://unraid-ip:8080/health
```

### Integration with Open Web UI

```javascript
// In Open Web UI configuration
const webhookUrl = "http://your-unraid-ip:8080/to-https/webhook/n8n-endpoint";
```

### Integration with n8n

```javascript
// In n8n webhook configuration
const webhookUrl = "https://your-unraid-ip:8443/to-http/openwebui-endpoint";
```

## 🎯 Success!

Your HTTPS-to-HTTP proxy is now running on Unraid and ready to bridge the communication between Open Web UI and n8n! The proxy handles all SSL certificate complexities and protocol conversions automatically.

## 📞 Support

- **GitHub Issues**: Report issues at the project repository
- **Unraid Forums**: Post in the Docker support section
- **Documentation**: Check the main README.md for detailed information
