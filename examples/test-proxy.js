// Example usage of the HTTPS-to-HTTP proxy middleware

const fetch = require('node-fetch'); // You may need to install: npm install node-fetch

// Example 1: Proxy HTTPS request to HTTP target (Open Web UI)
async function testHttpsToHttp() {
    try {
        console.log('Testing HTTPS to HTTP proxy...');
        
        const response = await fetch('https://localhost:8443/to-http/api/test', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                message: 'Hello from HTTPS client to HTTP server',
                timestamp: new Date().toISOString()
            }),
            // Ignore SSL certificate errors for self-signed certificates
            agent: new (require('https').Agent)({
                rejectUnauthorized: false
            })
        });
        
        console.log('Response status:', response.status);
        const data = await response.text();
        console.log('Response data:', data);
        
    } catch (error) {
        console.error('HTTPS to HTTP test failed:', error.message);
    }
}

// Example 2: Proxy HTTP request to HTTPS target (n8n)
async function testHttpToHttps() {
    try {
        console.log('Testing HTTP to HTTPS proxy...');
        
        const response = await fetch('http://localhost:8080/to-https/webhook/test', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                event: 'test_webhook',
                data: {
                    user: 'example_user',
                    action: 'button_click'
                },
                timestamp: new Date().toISOString()
            })
        });
        
        console.log('Response status:', response.status);
        const data = await response.text();
        console.log('Response data:', data);
        
    } catch (error) {
        console.error('HTTP to HTTPS test failed:', error.message);
    }
}

// Example 3: Health check
async function testHealthCheck() {
    try {
        console.log('Testing health check...');
        
        const response = await fetch('http://localhost:8080/health');
        const data = await response.json();
        console.log('Health check:', data);
        
    } catch (error) {
        console.error('Health check failed:', error.message);
    }
}

// Example 4: Using header-based proxy selection
async function testHeaderBasedProxy() {
    try {
        console.log('Testing header-based HTTPS proxy...');
        
        const response = await fetch('http://localhost:8080/api/data', {
            method: 'GET',
            headers: {
                'x-force-https': 'true',
                'Authorization': 'Bearer your-token-here'
            }
        });
        
        console.log('Response status:', response.status);
        const data = await response.text();
        console.log('Response data:', data);
        
    } catch (error) {
        console.error('Header-based proxy test failed:', error.message);
    }
}

// Run tests
async function runTests() {
    console.log('='.repeat(50));
    console.log('HTTPS-to-HTTP Proxy Test Suite');
    console.log('='.repeat(50));
    console.log('');
    
    // Wait a moment for server to start
    console.log('Waiting for proxy server to start...');
    await new Promise(resolve => setTimeout(resolve, 2000));
    
    await testHealthCheck();
    console.log('');
    
    await testHttpsToHttp();
    console.log('');
    
    await testHttpToHttps();
    console.log('');
    
    await testHeaderBasedProxy();
    console.log('');
    
    console.log('='.repeat(50));
    console.log('Tests completed');
    console.log('='.repeat(50));
}

// Run if this file is executed directly
if (require.main === module) {
    runTests().catch(console.error);
}

module.exports = {
    testHttpsToHttp,
    testHttpToHttps,
    testHealthCheck,
    testHeaderBasedProxy,
    runTests
};
