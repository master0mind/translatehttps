# Docker Deployment Guide for HTTPS-to-HTTP Proxy

## 📋 Overview

This directory contains all the necessary files to deploy the HTTPS-to-HTTP proxy middleware using Docker. The proxy can be deployed as a standalone container or as part of a Docker Compose stack.

## 🗂️ Docker Files

- **`Dockerfile`** - Main Docker image definition
- **`docker-compose.yml`** - Development/standalone deployment
- **`docker-compose.prod.yml`** - Production deployment with example services
- **`.env.docker`** - Environment configuration for Docker
- **`.dockerignore`** - Files to exclude from Docker build context
- **`docker-build.ps1`** - Windows PowerShell management script
- **`docker-build.sh`** - Linux/macOS Bash management script

## 🚀 Quick Start

### Option 1: Docker Compose (Recommended)

```bash
# 1. Copy and configure environment
cp .env.docker .env

# 2. Start the proxy
docker-compose up -d

# 3. Check status
docker-compose logs -f https-to-http-proxy
```

### Option 2: Docker Build & Run

```bash
# 1. Build the image
docker build -t https-to-http-proxy .

# 2. Run the container
docker run -d \
  --name https-to-http-proxy \
  -p 8080:8080 -p 8443:8443 \
  -v $(pwd)/certs:/app/certs \
  --env-file .env.docker \
  https-to-http-proxy
```

### Option 3: Management Scripts

**Windows (PowerShell):**
```powershell
# Build and run
.\docker-build.ps1 build
.\docker-build.ps1 run

# Check health
.\docker-build.ps1 health

# View logs
.\docker-build.ps1 logs
```

**Linux/macOS (Bash):**
```bash
# Make script executable
chmod +x docker-build.sh

# Build and run
./docker-build.sh build
./docker-build.sh run

# Check health
./docker-build.sh health
```

## ⚙️ Configuration

### Environment Variables

Key environment variables in `.env.docker`:

```env
# Server Configuration
HTTP_PORT=8080
HTTPS_PORT=8443

# Target URLs (update these!)
TARGET_HTTP_URL=http://localhost:3000    # Open Web UI
TARGET_HTTPS_URL=https://localhost:5678  # n8n

# Certificate paths
CERT_PATH=/app/certs/cert.pem
KEY_PATH=/app/certs/key.pem
```

### Certificate Management

The proxy supports multiple certificate sources:

1. **Auto-generated certificates** (default)
2. **Volume-mounted certificates**
3. **n8n certificate detection**

#### Volume Mounting Certificates

```yaml
volumes:
  # Mount your certificates
  - /path/to/your/certs:/app/certs:ro
  
  # Or mount specific files
  - /path/to/cert.pem:/app/certs/cert.pem:ro
  - /path/to/key.pem:/app/certs/key.pem:ro
```

## 🌐 Network Configuration

### Docker Compose Network

The proxy creates a bridge network for service communication:

```yaml
networks:
  proxy-network:
    driver: bridge
```

### Service Communication

For services running on the host system:
```yaml
extra_hosts:
  - "host.docker.internal:host-gateway"
```

Update target URLs to:
- `http://host.docker.internal:3000` (Open Web UI)
- `https://host.docker.internal:5678` (n8n)

## 🔍 Health Checks

The container includes built-in health checks:

```bash
# Check container health
docker ps
# Look for "healthy" status

# Manual health check
curl http://localhost:8080/health
```

## 📊 Monitoring & Logs

### View Logs
```bash
# Docker Compose
docker-compose logs -f https-to-http-proxy

# Direct Docker
docker logs -f https-to-http-proxy
```

### Resource Monitoring
```bash
# Container stats
docker stats https-to-http-proxy

# Resource limits (in docker-compose.yml)
deploy:
  resources:
    limits:
      memory: 256M
      cpus: '0.5'
```

## 🏭 Production Deployment

### Using Production Compose File

```bash
# Deploy production stack
docker-compose -f docker-compose.prod.yml up -d

# Include your actual services
docker-compose -f docker-compose.prod.yml -f your-services.yml up -d
```

### Registry Deployment

```bash
# Build and tag
docker build -t your-registry.com/https-to-http-proxy:v1.0.0 .

# Push to registry
docker push your-registry.com/https-to-http-proxy:v1.0.0

# Deploy on production server
docker pull your-registry.com/https-to-http-proxy:v1.0.0
docker run -d --name proxy \
  -p 8080:8080 -p 8443:8443 \
  your-registry.com/https-to-http-proxy:v1.0.0
```

## 🔧 Troubleshooting

### Common Issues

1. **Port conflicts**
   ```bash
   # Check what's using the ports
   netstat -tulpn | grep :8080
   netstat -tulpn | grep :8443
   ```

2. **Certificate issues**
   ```bash
   # Check certificate permissions
   docker exec -it https-to-http-proxy ls -la /app/certs/
   
   # Regenerate certificates
   docker exec -it https-to-http-proxy /bin/sh
   # Inside container: rm /app/certs/* && node server.js
   ```

3. **Network connectivity**
   ```bash
   # Test internal connectivity
   docker exec -it https-to-http-proxy curl http://host.docker.internal:3000
   ```

### Debug Mode

Run container with debug output:
```bash
docker run -it --rm \
  -p 8080:8080 -p 8443:8443 \
  -e NODE_ENV=development \
  -e LOG_LEVEL=debug \
  https-to-http-proxy
```

## 🎯 Integration Examples

### With Open Web UI
```yaml
# docker-compose.yml
services:
  proxy:
    # ... proxy configuration
    environment:
      - TARGET_HTTP_URL=http://openwebui:8080
      
  openwebui:
    image: ghcr.io/open-webui/open-webui:main
    # Configure to use proxy for n8n webhooks
```

### With n8n
```yaml
# docker-compose.yml
services:
  proxy:
    # ... proxy configuration
    environment:
      - TARGET_HTTPS_URL=https://n8n:5678
      
  n8n:
    image: n8nio/n8n:latest
    environment:
      - WEBHOOK_URL=https://your-domain.com:8443/to-http
```

## 🛡️ Security Considerations

1. **Use proper certificates in production**
2. **Configure firewall rules**
3. **Use Docker secrets for sensitive data**
4. **Regularly update the base image**
5. **Monitor container logs**

## 📚 Management Commands Reference

| Command | Description |
|---------|-------------|
| `build` | Build Docker image |
| `run` | Run container |
| `stop` | Stop and remove container |
| `restart` | Restart container |
| `logs` | View container logs |
| `shell` | Open shell in container |
| `health` | Check container health |
| `compose-up` | Start with Docker Compose |
| `compose-down` | Stop Docker Compose services |
| `clean` | Clean up Docker resources |

## 🎉 Success!

Your HTTPS-to-HTTP proxy is now ready for Docker deployment! The configuration supports:

- ✅ Multiple deployment options (Compose, standalone, production)
- ✅ Flexible certificate management
- ✅ Environment-based configuration
- ✅ Health checks and monitoring
- ✅ Cross-platform management scripts
- ✅ Production-ready security settings

Choose your preferred deployment method and update the target URLs to match your Open Web UI and n8n installations.
