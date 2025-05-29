<!-- Use this file to provide workspace-specific custom instructions to Copilot. For more details, visit https://code.visualstudio.com/docs/copilot/copilot-customization#_use-a-githubcopilotinstructionsmd-file -->

# HTTPS-to-HTTP Proxy Middleware Instructions

This project is an HTTPS-to-HTTP proxy middleware designed to bridge connections between:
- Open Web UI (HTTP only) 
- n8n (HTTPS webhooks only)

## Project Purpose
- Handle SSL certificate management and decryption
- Provide bidirectional proxy for POST/GET and other HTTP methods
- Enable secure communication between services with different protocol requirements

## Key Features
- HTTPS server with self-signed certificate support
- HTTP server for direct connections
- Configurable target URLs for both HTTP and HTTPS backends
- Proper header forwarding and request/response proxying
- Error handling for certificate issues and connection failures
- CORS support for web applications

## Development Guidelines
- Use environment variables for configuration
- Maintain security best practices for SSL handling
- Support both Windows and Unix-like systems
- Provide clear error messages for debugging
- Log all proxy requests for monitoring

## Architecture
- Express.js framework for HTTP/HTTPS servers
- Custom proxy logic for request forwarding
- SSL certificate generation utilities
- Environment-based configuration management
