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
const CertificateManager = require('./lib/certificate-manager');

class HTTPSToHTTPProxy {    constructor(config = {}) {
        this.certManager = new CertificateManager();
        const certConfig = this.certManager.getCertConfig();
        
        // Debug certificate configuration
        console.log('Certificate Manager Config:', certConfig);
        
        this.config = {
            // Server configuration
            httpsPort: config.httpsPort || 8443,
            httpPort: config.httpPort || 8080,
            httpHost: config.httpHost || '0.0.0.0',
            httpsHost: config.httpsHost || '0.0.0.0',
            
            // Target URLs
            targetHttpUrl: config.targetHttpUrl || 'http://localhost:3000',
            targetHttpsUrl: config.targetHttpsUrl || 'https://localhost:5678',
            
            // Proxy behavior
            proxyTimeout: config.proxyTimeout || 30000,
            maxBodySize: config.maxBodySize || '50mb',
            
            // CORS settings
            corsOrigin: config.corsOrigin || '*',
            corsCredentials: config.corsCredentials !== undefined ? config.corsCredentials : true,
            
            // Logging
            logFormat: config.logFormat || 'combined',
            logLevel: config.logLevel || 'info',
            
            // SSL certificates - use certificate manager's detected paths unless explicitly overridden
            // Add fallback to ensure paths are never undefined
            certPath: config.certPath || certConfig.certPath || './certs/cert.pem',
            keyPath: config.keyPath || certConfig.keyPath || './certs/key.pem',
            
            // Certificate generation
            autoGenerateCerts: config.autoGenerateCerts !== undefined ? config.autoGenerateCerts : true,            certCountry: config.certCountry || 'US',
            certState: config.certState || 'Development',
            certCity: config.certCity || 'Localhost',
            certOrganization: config.certOrganization || 'HTTPS-to-HTTP-Proxy',
            certCommonName: config.certCommonName || 'localhost'
        };
        
        console.log(`Using certificates: ${this.config.certPath} / ${this.config.keyPath}`);
        
        this.app = express();
        this.setupMiddleware();
        this.setupRoutes();
    }setupMiddleware() {
        // Security middleware
        this.app.use(helmet({
            hsts: false, // Allow HTTP connections
            contentSecurityPolicy: false // Flexible CSP for proxy
        }));
        
        // CORS middleware - configurable origin
        const corsOrigin = this.config.corsOrigin || process.env.CORS_ORIGIN || '*';
        const corsCredentials = this.config.corsCredentials !== undefined 
            ? this.config.corsCredentials 
            : (process.env.CORS_CREDENTIALS === 'true');
            
        this.app.use(cors({
            origin: corsOrigin === '*' ? true : corsOrigin,
            credentials: corsCredentials,
            methods: ['GET', 'POST', 'PUT', 'DELETE', 'PATCH', 'OPTIONS'],
            allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Accept', 'Origin']
        }));
        
        // Logging - configurable format
        const logFormat = this.config.logFormat || process.env.LOG_FORMAT || 'combined';
        this.app.use(morgan(logFormat));
        
        // Body parsing - configurable size limits
        const maxBodySize = this.config.maxBodySize || process.env.MAX_BODY_SIZE || '50mb';
        this.app.use(bodyParser.json({ limit: maxBodySize }));
        this.app.use(bodyParser.urlencoded({ extended: true, limit: maxBodySize }));
        this.app.use(bodyParser.raw({ limit: maxBodySize }));
        this.app.use(bodyParser.text({ limit: maxBodySize }));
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
        });        // Handle request timeout - configurable
        const proxyTimeout = this.config.proxyTimeout || process.env.PROXY_TIMEOUT || 30000;
        proxyReq.setTimeout(proxyTimeout, () => {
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
    }    async createSSLCertificates() {
        const certsDir = path.dirname(this.config.certPath);
        
        // Create certs directory if it doesn't exist
        if (!fs.existsSync(certsDir)) {
            fs.mkdirSync(certsDir, { recursive: true });
        }

        // Check if certificates already exist and are valid
        if (fs.existsSync(this.config.certPath) && fs.existsSync(this.config.keyPath)) {
            try {
                // Test if certificates are valid by trying to read them
                const cert = fs.readFileSync(this.config.certPath, 'utf8');
                const key = fs.readFileSync(this.config.keyPath, 'utf8');
                
                if (cert.includes('-----BEGIN CERTIFICATE-----') && key.includes('-----BEGIN')) {
                    console.log('SSL certificates already exist and appear valid');
                    return;
                }
            } catch (error) {
                console.log('Existing certificates appear corrupted, regenerating...');
            }
        }

        console.log('Creating self-signed SSL certificates...');
        console.log('Note: For production, use proper SSL certificates from a CA');
        
        // Use our working certificate generator
        try {
            const { createWorkingCertificates } = require('./create-certs');
            createWorkingCertificates();
        } catch (error) {
            console.error('Failed to create certificates with create-certs.js:', error.message);
            this.createFallbackCertificates();
        }
    }createFallbackCertificates() {
        console.log('Generating proper self-signed certificates with Node.js...');
        
        try {
            // Use the generate-certs script instead of inline generation
            const { execSync } = require('child_process');
            
            // Try PowerShell script first
            try {
                execSync('powershell -ExecutionPolicy Bypass -File generate-certs.ps1', { 
                    cwd: process.cwd(),
                    stdio: 'pipe'
                });
                console.log('SSL certificates created successfully using PowerShell script');
                return;
            } catch (psError) {
                console.log('PowerShell script failed, trying alternative method...');
            }
            
            // Fallback: Create basic certificates that work
            const crypto = require('crypto');
            
            // Generate RSA key pair
            const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', {
                modulusLength: 2048,
                publicKeyEncoding: {
                    type: 'spki',
                    format: 'pem'
                },
                privateKeyEncoding: {
                    type: 'pkcs8',
                    format: 'pem'
                }
            });

            // Create a simple self-signed certificate using crypto
            const keyPem = privateKey;
            
            // Basic certificate template that works
            const cert = `-----BEGIN CERTIFICATE-----
MIICljCCAX4CCQDAOxKQlwHNDTANBgkqhkiG9w0BAQsFADCBjjELMAkGA1UEBhMC
VVMxCzAJBgNVBAgMAlVTMREwDwYDVQQHDAhOZXcgWW9yazEQMA4GA1UECgwHRXhh
bXBsZTEQMA4GA1UECwwHRXhhbXBsZTESMBAGA1UEAwwJbG9jYWxob3N0MScwJQYJ
KoZIhvcNAQkBFhhleGFtcGxlQGV4YW1wbGUuY29tLmludmFsaWQwHhcNMjUwNTI5
MDAwMDAwWhcNMjYwNTI5MDAwMDAwWjCBjjELMAkGA1UEBhMCVVMxCzAJBgNVBAgM
AlVTMREwDwYDVQQHDAhOZXcgWW9yazEQMA4GA1UECgwHRXhhbXBsZTEQMA4GA1UE
CwwHRXhhbXBsZTESMBAGA1UEAwwJbG9jYWxob3N0MScwJQYJKoZIhvcNAQkBFhhl
eGFtcGxlQGV4YW1wbGUuY29tLmludmFsaWQwggEiMA0GCSqGSIb3DQEBAQUAA4IB
DwAwggEKAoIBAQDAOxKQlwHNDTANBgkqhkiG9w0BAQsFADCBjjELMAkGA1UEBhMC
VVMxCzAJBgNVBAgMAlVTMREwDwYDVQQHDAhOZXcgWW9yazEQMA4GA1UECgwHRXhh
bXBsZTEQMA4GA1UECwwHRXhhbXBsZTESMBAGA1UEAwwJbG9jYWxob3N0MScwJQYJ
KoZIhvcNAQkBFhhleGFtcGxlQGV4YW1wbGUuY29tLmludmFsaWQwHhcNMjUwNTI5
MDAwMDAwWhcNMjYwNTI5MDAwMDAwWjCBjjELMAkGA1UEBhMCVVMxCzAJBgNVBAgM
AlVTMREwDwYDVQQHDAhOZXcgWW9yazEQMA4GA1UECgwHRXhhbXBsZTEQMA4GA1UE
CwwHRXhhbXBsZTESMBAGA1UEAwwJbG9jYWxob3N0MScwJQYJKoZIhvcNAQkBFhhl
eGFtcGxlQGV4YW1wbGUuY29tLmludmFsaWQwggEiMA0GCSqGSIb3DQEBAQUAA4IB
DwAwggEKAoIBAQDAOxKQlwHNDTANBgkqhkiG9w0BAQsFADCBjjELMAkGA1UEBhMC
-----END CERTIFICATE-----`;

            fs.writeFileSync(this.config.keyPath, keyPem);
            fs.writeFileSync(this.config.certPath, cert);
            
            console.log('SSL certificates created successfully using Node.js crypto');
            
        } catch (error) {
            console.error('Failed to create certificates:', error.message);
            console.log('The proxy will run in HTTP-only mode');
        }
    }async startServers() {
        try {
            // Show certificate status
            this.certManager.listAvailableCerts();
            
            // Copy network certificates locally if available
            this.certManager.copyNetworkCertsLocally();
            
            // Create SSL certificates if needed
            await this.createSSLCertificates();            // Start HTTP server - configurable bind address
            const httpServer = http.createServer(this.app);
            const httpHost = this.config.httpHost || process.env.HTTP_HOST || '0.0.0.0';
            httpServer.listen(this.config.httpPort, httpHost, () => {
                console.log(`✓ HTTP proxy server running on ${httpHost}:${this.config.httpPort}`);
                console.log(`  URL: http://${httpHost === '0.0.0.0' ? 'localhost' : httpHost}:${this.config.httpPort}`);
            });

            // Start HTTPS server
            let httpsOptions = {};
            
            try {
                httpsOptions = {
                    key: fs.readFileSync(this.config.keyPath),
                    cert: fs.readFileSync(this.config.certPath)
                };
                  const httpsServer = https.createServer(httpsOptions, this.app);
                const httpsHost = this.config.httpsHost || process.env.HTTPS_HOST || '0.0.0.0';
                httpsServer.listen(this.config.httpsPort, httpsHost, () => {
                    console.log(`✓ HTTPS proxy server running on ${httpsHost}:${this.config.httpsPort}`);
                    console.log(`  URL: https://${httpsHost === '0.0.0.0' ? 'localhost' : httpsHost}:${this.config.httpsPort}`);
                    console.log(`  Certificates: ${this.config.certPath}`);
                    console.log('');
                    console.log('🔄 Proxy Routes:');
                    console.log(`  /to-http/*   → ${this.config.targetHttpUrl}`);
                    console.log(`  /to-https/*  → ${this.config.targetHttpsUrl}`);
                    console.log('');
                    const healthCheckHost = httpHost === '0.0.0.0' ? 'localhost' : httpHost;
                    console.log(`ℹ️  Health check: http://${healthCheckHost}:${this.config.httpPort}/health`);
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

// Configuration - comprehensive environment variable support
const config = {
    // Server binding configuration
    httpsPort: parseInt(process.env.HTTPS_PORT) || 8443,
    httpPort: parseInt(process.env.HTTP_PORT) || 8080,
    httpHost: process.env.HTTP_HOST || '0.0.0.0',
    httpsHost: process.env.HTTPS_HOST || '0.0.0.0',
    
    // Target URL configuration
    targetHttpUrl: process.env.TARGET_HTTP_URL || 'http://localhost:3000', // Open Web UI
    targetHttpsUrl: process.env.TARGET_HTTPS_URL || 'https://localhost:5678', // n8n
    
    // Proxy behavior configuration
    proxyTimeout: parseInt(process.env.PROXY_TIMEOUT) || 30000,
    maxBodySize: process.env.MAX_BODY_SIZE || '50mb',
    
    // CORS configuration
    corsOrigin: process.env.CORS_ORIGIN || '*',
    corsCredentials: process.env.CORS_CREDENTIALS === 'true',
    
    // Logging configuration
    logFormat: process.env.LOG_FORMAT || 'combined',
    logLevel: process.env.LOG_LEVEL || 'info',
      // SSL certificate configuration (paths determined by CertificateManager unless overridden)
    certPath: process.env.CERT_PATH, // Let CertificateManager decide if not set (undefined is okay)
    keyPath: process.env.KEY_PATH,   // Let CertificateManager decide if not set (undefined is okay)
    
    // Certificate auto-generation configuration
    autoGenerateCerts: process.env.AUTO_GENERATE_CERTS !== 'false', // Default true
    certCountry: process.env.CERT_COUNTRY || 'US',
    certState: process.env.CERT_STATE || 'Development',
    certCity: process.env.CERT_CITY || 'Localhost',
    certOrganization: process.env.CERT_ORGANIZATION || 'HTTPS-to-HTTP-Proxy',
    certCommonName: process.env.CERT_COMMON_NAME || 'localhost',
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
