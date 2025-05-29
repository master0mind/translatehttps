# HTTPS-to-HTTP Proxy Middleware
FROM node:20-alpine

# Set working directory
WORKDIR /app

# Create certificates directory with proper permissions
RUN mkdir -p /app/certs/n8n && \
    chown -R node:node /app

# Copy package files first for better caching
COPY package*.json ./

# Install dependencies
RUN npm ci --only=production && \
    npm cache clean --force

# Install OpenSSL for certificate generation
RUN apk add --no-cache openssl

# Copy application code
COPY . .

# Create non-root user and set permissions
RUN chown -R node:node /app
USER node

# Create certificates directory with proper ownership
RUN mkdir -p /app/certs/n8n

# Expose ports
EXPOSE 8080 8443

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD node -e "const http = require('http'); \
    const req = http.request({hostname: 'localhost', port: 8080, path: '/health', timeout: 5000}, (res) => { \
        if (res.statusCode === 200) process.exit(0); else process.exit(1); \
    }); \
    req.on('error', () => process.exit(1)); \
    req.end();"

# Set environment variables with comprehensive defaults
ENV NODE_ENV=production
ENV HTTP_PORT=8080
ENV HTTPS_PORT=8443
ENV HTTP_HOST=0.0.0.0
ENV HTTPS_HOST=0.0.0.0
ENV TARGET_HTTP_URL=http://localhost:3000
ENV TARGET_HTTPS_URL=https://localhost:5678
ENV PROXY_TIMEOUT=30000
ENV MAX_BODY_SIZE=50mb
ENV CORS_ORIGIN=*
ENV CORS_CREDENTIALS=true
ENV LOG_FORMAT=combined
ENV LOG_LEVEL=info
ENV AUTO_GENERATE_CERTS=true
ENV CERT_COUNTRY=US
ENV CERT_STATE=Development
ENV CERT_CITY=Localhost
ENV CERT_ORGANIZATION=HTTPS-to-HTTP-Proxy
ENV CERT_COMMON_NAME=localhost

# Start the application
CMD ["npm", "start"]
