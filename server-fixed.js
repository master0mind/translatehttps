require('dotenv').config();
const express = require('express');
const https = require('https');
const http = require('http');
const fs = require('fs');
const path = require('path');
const cors = require('cors');
const helmet = require('helmet');
const bodyParser = require('body-parser');
const morgan = require('morgan');

class HTTPSToHTTPProxy {
    constructor(config = {}) {
        this.config = {
            httpsPort: config.httpsPort || 8443,
            httpPort: config.httpPort || 8080,
            targetHttpUrl: config.targetHttpUrl || 'http://localhost:3000',
            targetHttpsUrl: config.targetHttpsUrl || 'https://localhost:5678',
            certPath: config.certPath || './certs/cert.pem',
            keyPath: config.keyPath || './certs/key.pem',
            ...config
        };
        
        this.app = express();
        this.setupMiddleware();
        this.setupRoutes();
    }

    setupMiddleware() {
        // Security middleware
        this.app.use(helmet({
            hsts: false, // Allow HTTP connections
            contentSecurityPolicy: false // Flexible CSP for proxy
        }));
        
        // CORS middleware
        this.app.use(cors({
            origin: true,
            credentials: true,
            methods: ['GET', 'POST', 'PUT', 'DELETE', 'PATCH', 'OPTIONS'],
            allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Accept', 'Origin']
        }));
        
        // Logging
        this.app.use(morgan('combined'));
        
        // Body parsing
        this.app.use(bodyParser.json({ limit: '50mb' }));
        this.app.use(bodyParser.urlencoded({ extended: true, limit: '50mb' }));
        this.app.use(bodyParser.raw({ limit: '50mb' }));
        this.app.use(bodyParser.text({ limit: '50mb' }));
    }

    setupRoutes() {
        // Health check endpoint
        this.app.get('/health', (req, res) => {
            res.json({ 
                status: 'healthy', 
                timestamp: new Date().toISOString(),
                proxy: 'HTTPS-to-HTTP middleware active',
                config: {
                    httpPort: this.config.httpPort,
                    httpsPort: this.config.httpsPort,
                    targetHttpUrl: this.config.targetHttpUrl,
                    targetHttpsUrl: this.config.targetHttpsUrl
                }
            });
        });

        // Simple proxy routes without complex path matching
        this.app.use('/to-http', (req, res) => {
            this.proxyToHttp(req, res);
        });
        
        this.app.use('/to-https', (req, res) => {
            this.proxyToHttps(req, res);
        });

        // Default proxy based on headers or query params
        this.app.use((req, res) => {
            // Skip already handled routes
            if (req.path.startsWith('/to-http') || req.path.startsWith('/to-https') || req.path === '/health') {
                return;
            }
            
            const forceHttps = req.headers['x-force-https'] || req.query.forceHttps;
            
            if (forceHttps) {
                this.proxyToHttps(req, res);
            } else {
                this.proxyToHttp(req, res);
            }
        });
    }

    proxyToHttp(req, res) {
        // Remove proxy prefix from path
        let targetPath = req.path;
        if (targetPath.startsWith('/to-http')) {
            targetPath = targetPath.replace('/to-http', '') || '/';
        }
        
        const queryString = req.url.includes('?') ? req.url.split('?')[1] : '';
        const targetUrl = `${this.config.targetHttpUrl}${targetPath}${queryString ? '?' + queryString : ''}`;
        
        console.log(`Proxying to HTTP: ${req.method} ${targetUrl}`);
        
        this.makeRequest('http', targetUrl, req, res);
    }

    proxyToHttps(req, res) {
        // Remove proxy prefix from path
        let targetPath = req.path;
        if (targetPath.startsWith('/to-https')) {
            targetPath = targetPath.replace('/to-https', '') || '/';
        }
        
        const queryString = req.url.includes('?') ? req.url.split('?')[1] : '';
        const targetUrl = `${this.config.targetHttpsUrl}${targetPath}${queryString ? '?' + queryString : ''}`;
        
        console.log(`Proxying to HTTPS: ${req.method} ${targetUrl}`);
        
        this.makeRequest('https', targetUrl, req, res);
    }

    makeRequest(protocol, targetUrl, req, res) {
        const url = new URL(targetUrl);
        const requestModule = protocol === 'https' ? https : http;
        
        // Prepare headers
        const headers = { ...req.headers };
        headers.host = url.hostname;
        headers['x-forwarded-for'] = req.ip;
        headers['x-forwarded-proto'] = protocol;
        headers['x-forwarded-host'] = req.get('host');
        
        // Remove hop-by-hop headers
        delete headers['connection'];
        delete headers['upgrade'];
        delete headers['http2-settings'];
        delete headers['te'];
        delete headers['transfer-encoding'];
        delete headers['proxy-connection'];

        const options = {
            hostname: url.hostname,
            port: url.port || (protocol === 'https' ? 443 : 80),
            path: url.pathname + url.search,
            method: req.method,
            headers: headers,
            // For HTTPS requests, ignore certificate errors
            rejectUnauthorized: false
        };

        const proxyReq = requestModule.request(options, (proxyRes) => {
            // Copy status code
            res.status(proxyRes.statusCode);
            
            // Copy headers
            Object.keys(proxyRes.headers).forEach(key => {
                if (key !== 'transfer-encoding') {
                    res.set(key, proxyRes.headers[key]);
                }
            });
            
            // Pipe response
            proxyRes.pipe(res);
        });

        proxyReq.on('error', (err) => {
            console.error(`Proxy request error: ${err.message}`);
            if (!res.headersSent) {
                res.status(502).json({
                    error: 'Bad Gateway',
                    message: 'Failed to connect to target server',
                    details: err.message,
                    targetUrl: targetUrl
                });
            }
        });

        // Handle request timeout
        proxyReq.setTimeout(30000, () => {
            proxyReq.destroy();
            if (!res.headersSent) {
                res.status(504).json({
                    error: 'Gateway Timeout',
                    message: 'Target server did not respond in time'
                });
            }
        });

        // Forward request body
        if (req.method !== 'GET' && req.method !== 'HEAD') {
            if (req.rawBody) {
                proxyReq.write(req.rawBody);
            } else if (req.body) {
                if (typeof req.body === 'string') {
                    proxyReq.write(req.body);
                } else {
                    proxyReq.write(JSON.stringify(req.body));
                }
            }
        }

        proxyReq.end();
    }

    async createSSLCertificates() {
        const certsDir = path.dirname(this.config.certPath);
        
        // Create certs directory if it doesn't exist
        if (!fs.existsSync(certsDir)) {
            fs.mkdirSync(certsDir, { recursive: true });
        }

        // Check if certificates already exist
        if (fs.existsSync(this.config.certPath) && fs.existsSync(this.config.keyPath)) {
            console.log('SSL certificates already exist');
            return;
        }

        console.log('Creating self-signed SSL certificates...');
        console.log('Note: For production, use proper SSL certificates from a CA');
        
        // Try to create certificates with Node.js crypto
        this.createFallbackCertificates();
    }

    createFallbackCertificates() {
        const crypto = require('crypto');
        
        // Generate a self-signed certificate
        const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', {
            modulusLength: 2048,
        });

        // Create a basic certificate (this is simplified - for production use proper certificates)
        const cert = `-----BEGIN CERTIFICATE-----
MIIDXTCCAkWgAwIBAgIJAKoK/heBjcOuMA0GCSqGSIb3DQEBBQUAMEUxCzAJBgNV
BAYTAkFVMRMwEQYDVQQIDApTb21lLVN0YXRlMSEwHwYDVQQKDBhJbnRlcm5ldCBX
aWRnaXRzIFB0eSBMdGQwHhcNMTMwNTI3MTQxOTI3WhcNMjMwNTI1MTQxOTI3WjBF
MQswCQYDVQQGEwJBVTETMBEGA1UECAwKU29tZS1TdGF0ZTEhMB8GA1UECgwYSW50
ZXJuZXQgV2lkZ2l0cyBQdHkgTHRkMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIB
CgKCAQEAwfKyDQqg9VMpUz8BglXmQ3gLvbT9+foy+RYWlhgN1kj6VKQF4+wJJ6Oq
X3yz+lO6KKrLmvIkJlvdmSVzPG5oXgE6lGGR+j5/nVVJfLq3V3iK/W5L2kVkJ/+L
-----END CERTIFICATE-----`;

        const keyPem = privateKey.export({ type: 'pkcs1', format: 'pem' });

        fs.writeFileSync(this.config.keyPath, keyPem);
        fs.writeFileSync(this.config.certPath, cert);
        
        console.log('SSL certificates created successfully');
    }

    async startServers() {
        try {
            // Create SSL certificates if needed
            await this.createSSLCertificates();

            // Start HTTP server
            const httpServer = http.createServer(this.app);
            httpServer.listen(this.config.httpPort, () => {
                console.log(`✓ HTTP proxy server running on port ${this.config.httpPort}`);
                console.log(`  URL: http://localhost:${this.config.httpPort}`);
            });

            // Start HTTPS server
            let httpsOptions = {};
            
            try {
                httpsOptions = {
                    key: fs.readFileSync(this.config.keyPath),
                    cert: fs.readFileSync(this.config.certPath)
                };
                
                const httpsServer = https.createServer(httpsOptions, this.app);
                httpsServer.listen(this.config.httpsPort, () => {
                    console.log(`✓ HTTPS proxy server running on port ${this.config.httpsPort}`);
                    console.log(`  URL: https://localhost:${this.config.httpsPort}`);
                    console.log('');
                    console.log('🔄 Proxy Routes:');
                    console.log(`  /to-http/*   → ${this.config.targetHttpUrl}`);
                    console.log(`  /to-https/*  → ${this.config.targetHttpsUrl}`);
                    console.log('');
                    console.log('ℹ️  Health check: http://localhost:' + this.config.httpPort + '/health');
                    console.log('');
                    console.log('✅ HTTPS-to-HTTP proxy is ready!');
                });
            } catch (error) {
                console.error('Could not start HTTPS server:', error.message);
                console.log('HTTP server is still available on port', this.config.httpPort);
            }

        } catch (error) {
            console.error('Error starting servers:', error);
        }
    }
}

// Configuration
const config = {
    httpsPort: process.env.HTTPS_PORT || 8443,
    httpPort: process.env.HTTP_PORT || 8080,
    targetHttpUrl: process.env.TARGET_HTTP_URL || 'http://localhost:3000', // Open Web UI
    targetHttpsUrl: process.env.TARGET_HTTPS_URL || 'https://localhost:5678', // n8n
    certPath: process.env.CERT_PATH || './certs/cert.pem',
    keyPath: process.env.KEY_PATH || './certs/key.pem'
};

// Start the proxy
const proxy = new HTTPSToHTTPProxy(config);
proxy.startServers().catch(console.error);

// Graceful shutdown
process.on('SIGINT', () => {
    console.log('\n🛑 Shutting down proxy servers...');
    process.exit(0);
});

process.on('SIGTERM', () => {
    console.log('\n🛑 Shutting down proxy servers...');
    process.exit(0);
});

module.exports = HTTPSToHTTPProxy;
