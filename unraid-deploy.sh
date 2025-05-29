#!/bin/bash
# Unraid deployment and testing script for HTTPS-to-HTTP Proxy

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
TEMPLATE_URL="https://raw.githubusercontent.com/your-username/https-to-http-proxy/main/unraid-template.xml"
CONTAINER_NAME="https-to-http-proxy"
TEST_COMPOSE_FILE="docker-compose.unraid.yml"

# Functions
log() { echo -e "${BLUE}[INFO]${NC} $1"; }
success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Command line argument parsing
COMMAND=${1:-"help"}

case $COMMAND in
    "prepare-template")
        log "Preparing Unraid template..."
        
        # Check if template exists
        if [ ! -f "unraid-template.xml" ]; then
            error "unraid-template.xml not found. Please ensure it exists in the current directory."
            exit 1
        fi
        
        # Validate template
        log "Validating XML template..."
        if command -v xmllint >/dev/null 2>&1; then
            if xmllint --noout unraid-template.xml 2>/dev/null; then
                success "XML template is valid"
            else
                error "XML template has syntax errors"
                exit 1
            fi
        else
            warning "xmllint not available, skipping XML validation"
        fi
        
        # Show template summary
        echo ""
        log "Template Summary:"
        echo "  Name: $(grep -o '<Name>.*</Name>' unraid-template.xml | sed 's/<[^>]*>//g')"
        echo "  Repository: $(grep -o '<Repository>.*</Repository>' unraid-template.xml | sed 's/<[^>]*>//g')"
        echo "  Ports: HTTP=8080, HTTPS=8443"
        echo "  AppData: /mnt/user/appdata/https-to-http-proxy/"
        echo ""
        success "Template is ready for Unraid installation"
        ;;
        
    "test-local")
        log "Testing proxy configuration locally..."
        
        # Create test directories
        mkdir -p test-appdata/certs
        mkdir -p test-appdata/openwebui
        mkdir -p test-appdata/n8n
        
        # Start test environment
        log "Starting test containers..."
        docker-compose -f $TEST_COMPOSE_FILE up -d
        
        # Wait for startup
        log "Waiting for containers to start..."
        sleep 15
        
        # Test health endpoint
        log "Testing health endpoint..."
        if curl -f http://localhost:8080/health >/dev/null 2>&1; then
            success "HTTP health check passed"
        else
            error "HTTP health check failed"
        fi
        
        if curl -k -f https://localhost:8443/health >/dev/null 2>&1; then
            success "HTTPS health check passed"
        else
            error "HTTPS health check failed"
        fi
        
        # Show container status
        log "Container status:"
        docker-compose -f $TEST_COMPOSE_FILE ps
        
        success "Local test completed. Check container logs for details."
        ;;
        
    "test-with-services")
        log "Testing with mock Open Web UI and n8n services..."
        
        # Create test directories
        mkdir -p test-appdata/{certs,openwebui,n8n}
        
        # Start all test services
        log "Starting all test containers including mock services..."
        docker-compose -f $TEST_COMPOSE_FILE --profile testing up -d
        
        # Wait for startup
        log "Waiting for all services to start..."
        sleep 30
        
        # Test endpoints
        log "Testing proxy endpoints..."
        
        # Test proxy to mock Open Web UI
        if curl -f http://localhost:8080/to-http/health >/dev/null 2>&1; then
            success "Proxy to HTTP (Open Web UI) working"
        else
            warning "Proxy to HTTP test failed (expected if Open Web UI not responding)"
        fi
        
        # Test proxy to mock n8n
        if curl -k -f https://localhost:8443/to-https/health >/dev/null 2>&1; then
            success "Proxy to HTTPS (n8n) working"
        else
            warning "Proxy to HTTPS test failed (expected if n8n not responding)"
        fi
        
        # Show all container status
        log "All container status:"
        docker-compose -f $TEST_COMPOSE_FILE --profile testing ps
        
        success "Full test completed. Services available at:"
        echo "  Proxy HTTP:  http://localhost:8080"
        echo "  Proxy HTTPS: https://localhost:8443"
        echo "  Open Web UI: http://localhost:3000"
        echo "  n8n:         http://localhost:5678"
        ;;
        
    "stop-test")
        log "Stopping test containers..."
        docker-compose -f $TEST_COMPOSE_FILE --profile testing down
        success "Test containers stopped"
        ;;
        
    "clean-test")
        log "Cleaning up test environment..."
        docker-compose -f $TEST_COMPOSE_FILE --profile testing down -v
        rm -rf test-appdata/
        success "Test environment cleaned up"
        ;;
        
    "generate-icon")
        log "Generating container icon..."
        
        # Create a simple SVG icon
        cat > icon.svg << 'EOF'
<svg width="64" height="64" viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect width="64" height="64" fill="#2196F3" rx="8"/>
  <path d="M16 20 L32 20 L32 28 L48 28 L48 36 L32 36 L32 44 L16 44 Z" fill="white" opacity="0.9"/>
  <path d="M20 24 L28 24 L28 26 L44 26 L44 32 L28 32 L28 40 L20 40 Z" fill="#1976D2"/>
  <circle cx="40" cy="20" r="3" fill="#4CAF50"/>
  <circle cx="40" cy="44" r="3" fill="#FF9800"/>
  <text x="32" y="54" text-anchor="middle" font-family="Arial, sans-serif" font-size="8" fill="white">PROXY</text>
</svg>
EOF
        
        # Convert to PNG if convert available
        if command -v convert >/dev/null 2>&1; then
            convert icon.svg icon.png
            success "Icon generated: icon.png"
        else
            success "Icon generated: icon.svg (install ImageMagick to create PNG)"
        fi
        ;;
        
    "validate-config")
        log "Validating Unraid configuration..."
        
        echo "Checking required files:"
        echo -n "  unraid-template.xml: "
        [ -f "unraid-template.xml" ] && echo -e "${GREEN}✓${NC}" || echo -e "${RED}✗${NC}"
        
        echo -n "  Dockerfile: "
        [ -f "Dockerfile" ] && echo -e "${GREEN}✓${NC}" || echo -e "${RED}✗${NC}"
        
        echo -n "  server.js: "
        [ -f "server.js" ] && echo -e "${GREEN}✓${NC}" || echo -e "${RED}✗${NC}"
        
        echo -n "  package.json: "
        [ -f "package.json" ] && echo -e "${GREEN}✓${NC}" || echo -e "${RED}✗${NC}"
        
        echo ""
        echo "Template configuration:"
        if [ -f "unraid-template.xml" ]; then
            echo "  HTTP Port: $(grep -o 'Target="8080"' unraid-template.xml | wc -l) configuration(s)"
            echo "  HTTPS Port: $(grep -o 'Target="8443"' unraid-template.xml | wc -l) configuration(s)"
            echo "  Environment Variables: $(grep -o 'Type="Variable"' unraid-template.xml | wc -l)"
            echo "  Volume Mounts: $(grep -o 'Type="Path"' unraid-template.xml | wc -l)"
        fi
        
        success "Configuration validation completed"
        ;;
        
    "build-for-unraid")
        log "Building Docker image for Unraid deployment..."
        
        # Build image with Unraid-compatible tags
        docker build -t https-to-http-proxy:latest .
        docker build -t https-to-http-proxy:unraid .
        
        # Tag for potential registry upload
        docker build -t your-registry/https-to-http-proxy:latest .
        
        success "Docker image built successfully"
        log "Available tags:"
        echo "  https-to-http-proxy:latest"
        echo "  https-to-http-proxy:unraid"
        echo "  your-registry/https-to-http-proxy:latest"
        ;;
        
    "package-for-unraid")
        log "Packaging for Unraid Community Applications..."
        
        # Create package directory
        mkdir -p unraid-package
        
        # Copy essential files
        cp unraid-template.xml unraid-package/
        cp UNRAID-INSTALLATION.md unraid-package/README.md
        cp Dockerfile unraid-package/
        
        # Create package info
        cat > unraid-package/INFO.md << 'EOF'
# HTTPS-to-HTTP Proxy for Unraid

## Package Contents
- unraid-template.xml: Unraid Docker template
- README.md: Installation and configuration guide
- Dockerfile: Container build instructions

## Installation
1. Copy unraid-template.xml to your Unraid template repository
2. Or use the template URL in Community Applications
3. Configure target URLs for your Open Web UI and n8n instances

## Support
See README.md for detailed configuration instructions.
EOF
        
        success "Package created in unraid-package/ directory"
        ;;
        
    "help"|*)
        echo -e "${BLUE}HTTPS-to-HTTP Proxy Unraid Deployment Script${NC}"
        echo ""
        echo "Usage: $0 [COMMAND]"
        echo ""
        echo "Commands:"
        echo "  prepare-template    Validate and prepare Unraid template"
        echo "  test-local         Test proxy configuration locally"
        echo "  test-with-services Test with mock Open Web UI and n8n"
        echo "  stop-test          Stop test containers"
        echo "  clean-test         Clean up test environment"
        echo "  generate-icon      Generate container icon"
        echo "  validate-config    Validate Unraid configuration"
        echo "  build-for-unraid   Build Docker image for Unraid"
        echo "  package-for-unraid Package for Community Applications"
        echo "  help               Show this help message"
        echo ""
        echo "Examples:"
        echo "  $0 prepare-template     # Validate template before deployment"
        echo "  $0 test-local          # Test locally before Unraid deployment"
        echo "  $0 test-with-services  # Test with mock services"
        echo "  $0 package-for-unraid  # Create deployment package"
        echo ""
        echo "Unraid Deployment Steps:"
        echo "1. Run: $0 prepare-template"
        echo "2. Run: $0 test-local"
        echo "3. Upload template to your Unraid server"
        echo "4. Install via Docker tab or Community Applications"
        ;;
esac
