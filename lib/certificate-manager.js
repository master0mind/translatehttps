// Configuration helper for certificate management
const fs = require('fs');
const path = require('path');

class CertificateManager {
    constructor() {
        this.networkCertPath = '\\\\Tower\\NAS\\certs';
        this.localCertPath = './certs';
        this.n8nCertPath = './certs/n8n';
    }    /**
     * Check if local n8n certificates are available
     */
    checkLocalN8nCerts() {
        try {
            // Check for common n8n certificate file names
            const possibleCertFiles = [
                'cert.pem', 'certificate.pem', 'server.crt', 'fullchain.pem',
                'n8n.crt', 'n8n.pem', 'tls.crt'
            ];
            const possibleKeyFiles = [
                'key.pem', 'private.key', 'server.key', 'privkey.pem',
                'n8n.key', 'tls.key'
            ];
            
            let certFile = null;
            let keyFile = null;
            
            // Find certificate file
            for (const file of possibleCertFiles) {
                const fullPath = path.join(this.n8nCertPath, file);
                if (fs.existsSync(fullPath)) {
                    certFile = fullPath;
                    break;
                }
            }
            
            // Find key file
            for (const file of possibleKeyFiles) {
                const fullPath = path.join(this.n8nCertPath, file);
                if (fs.existsSync(fullPath)) {
                    keyFile = fullPath;
                    break;
                }
            }
            
            if (certFile && keyFile) {
                return { certFile, keyFile };
            }
            
            return false;
        } catch (error) {
            console.log('Local n8n certificates not accessible:', error.message);
            return false;
        }
    }

    /**
     * Check if network certificates are available
     */
    checkNetworkCerts() {
        try {
            const certFile = path.join(this.networkCertPath, 'cert.pem');
            const keyFile = path.join(this.networkCertPath, 'key.pem');
            
            return fs.existsSync(certFile) && fs.existsSync(keyFile);
        } catch (error) {
            console.log('Network certificates not accessible:', error.message);
            return false;
        }
    }

    /**
     * Check if local certificates are available
     */
    checkLocalCerts() {
        try {
            const certFile = path.join(this.localCertPath, 'cert.pem');
            const keyFile = path.join(this.localCertPath, 'key.pem');
            
            return fs.existsSync(certFile) && fs.existsSync(keyFile);
        } catch (error) {
            return false;
        }
    }    /**
     * Get the best available certificate configuration
     */
    getCertConfig() {
        // Priority: 1. Local n8n certs, 2. Network certs, 3. Local certs, 4. Generate
        const localN8nCerts = this.checkLocalN8nCerts();
        if (localN8nCerts) {
            console.log('✓ Using n8n certificates from local n8n folder');
            return {
                certPath: localN8nCerts.certFile,
                keyPath: localN8nCerts.keyFile,
                source: 'local-n8n'
            };
        } else if (this.checkNetworkCerts()) {
            console.log('✓ Using n8n certificates from network location');
            return {
                certPath: path.join(this.networkCertPath, 'cert.pem'),
                keyPath: path.join(this.networkCertPath, 'key.pem'),
                source: 'network'
            };
        } else if (this.checkLocalCerts()) {
            console.log('✓ Using local certificates');
            return {
                certPath: path.join(this.localCertPath, 'cert.pem'),
                keyPath: path.join(this.localCertPath, 'key.pem'),
                source: 'local'
            };
        } else {
            console.log('ℹ️ No certificates found, will generate local certificates');
            return {
                certPath: path.join(this.localCertPath, 'cert.pem'),
                keyPath: path.join(this.localCertPath, 'key.pem'),
                source: 'generate'
            };
        }
    }

    /**
     * Copy network certificates to local directory for backup
     */
    copyNetworkCertsLocally() {
        if (!this.checkNetworkCerts()) {
            return false;
        }

        try {
            // Ensure local certs directory exists
            if (!fs.existsSync(this.localCertPath)) {
                fs.mkdirSync(this.localCertPath, { recursive: true });
            }

            const networkCert = fs.readFileSync(path.join(this.networkCertPath, 'cert.pem'));
            const networkKey = fs.readFileSync(path.join(this.networkCertPath, 'key.pem'));

            fs.writeFileSync(path.join(this.localCertPath, 'n8n-cert.pem'), networkCert);
            fs.writeFileSync(path.join(this.localCertPath, 'n8n-key.pem'), networkKey);

            console.log('✓ Network certificates copied to local backup');
            return true;
        } catch (error) {
            console.error('Failed to copy network certificates:', error.message);
            return false;
        }
    }    /**
     * List all available certificates
     */
    listAvailableCerts() {
        console.log('\n📋 Certificate Status:');
        
        const localN8nCerts = this.checkLocalN8nCerts();
        if (localN8nCerts) {
            console.log('  ✓ Local n8n: ./certs/n8n/');
            console.log(`    - Certificate: ${path.basename(localN8nCerts.certFile)}`);
            console.log(`    - Key: ${path.basename(localN8nCerts.keyFile)}`);
        } else {
            console.log('  ✗ Local n8n: Not found in ./certs/n8n/');
        }
        
        if (this.checkNetworkCerts()) {
            console.log('  ✓ Network (n8n): \\\\Tower\\NAS\\certs\\');
        } else {
            console.log('  ✗ Network (n8n): Not accessible');
        }

        if (this.checkLocalCerts()) {
            console.log('  ✓ Local: ./certs/');
        } else {
            console.log('  ✗ Local: Not found');
        }

        // Check for backup n8n certificates
        try {
            const backupCert = path.join(this.localCertPath, 'n8n-cert.pem');
            const backupKey = path.join(this.localCertPath, 'n8n-key.pem');
            
            if (fs.existsSync(backupCert) && fs.existsSync(backupKey)) {
                console.log('  ✓ Local n8n backup: ./certs/n8n-*.pem');
            }
        } catch (error) {
            // Ignore
        }

        console.log('');
    }
}

module.exports = CertificateManager;
