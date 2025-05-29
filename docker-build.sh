#!/bin/bash
# Docker build and deployment script for HTTPS-to-HTTP Proxy

set -e

# Configuration
IMAGE_NAME="https-to-http-proxy"
IMAGE_TAG="latest"
REGISTRY="" # Set your Docker registry here (e.g., "your-registry.com/")
CONTAINER_NAME="https-to-http-proxy"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
log() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Command line argument parsing
COMMAND=${1:-"help"}

case $COMMAND in
    "build")
        log "Building Docker image..."
        docker build -t $IMAGE_NAME:$IMAGE_TAG .
        success "Docker image built successfully: $IMAGE_NAME:$IMAGE_TAG"
        ;;
        
    "run")
        log "Running Docker container..."
        
        # Stop existing container if running
        if docker ps -q -f name=$CONTAINER_NAME | grep -q .; then
            warning "Stopping existing container..."
            docker stop $CONTAINER_NAME
            docker rm $CONTAINER_NAME
        fi
        
        # Run new container
        docker run -d \
            --name $CONTAINER_NAME \
            --restart unless-stopped \
            -p 8080:8080 \
            -p 8443:8443 \
            -v $(pwd)/certs:/app/certs \
            --env-file .env.docker \
            $IMAGE_NAME:$IMAGE_TAG
            
        success "Container started: $CONTAINER_NAME"
        log "HTTP Proxy: http://localhost:8080"
        log "HTTPS Proxy: https://localhost:8443"
        log "Health Check: http://localhost:8080/health"
        ;;
        
    "stop")
        log "Stopping Docker container..."
        if docker ps -q -f name=$CONTAINER_NAME | grep -q .; then
            docker stop $CONTAINER_NAME
            docker rm $CONTAINER_NAME
            success "Container stopped and removed"
        else
            warning "Container not running"
        fi
        ;;
        
    "logs")
        log "Showing container logs..."
        docker logs -f $CONTAINER_NAME
        ;;
        
    "shell")
        log "Opening shell in container..."
        docker exec -it $CONTAINER_NAME /bin/sh
        ;;
        
    "restart")
        log "Restarting container..."
        docker restart $CONTAINER_NAME
        success "Container restarted"
        ;;
        
    "push")
        if [ -z "$REGISTRY" ]; then
            error "Registry not configured. Please set REGISTRY variable in this script."
            exit 1
        fi
        
        FULL_IMAGE_NAME="$REGISTRY$IMAGE_NAME:$IMAGE_TAG"
        log "Tagging image for registry..."
        docker tag $IMAGE_NAME:$IMAGE_TAG $FULL_IMAGE_NAME
        
        log "Pushing to registry..."
        docker push $FULL_IMAGE_NAME
        success "Image pushed to registry: $FULL_IMAGE_NAME"
        ;;
        
    "health")
        log "Checking container health..."
        if docker ps -q -f name=$CONTAINER_NAME | grep -q .; then
            log "Container is running"
            log "Testing health endpoint..."
            if curl -f http://localhost:8080/health > /dev/null 2>&1; then
                success "Health check passed"
            else
                error "Health check failed"
                exit 1
            fi
        else
            error "Container is not running"
            exit 1
        fi
        ;;
        
    "compose-up")
        log "Starting services with Docker Compose..."
        docker-compose up -d
        success "Services started"
        ;;
        
    "compose-down")
        log "Stopping services with Docker Compose..."
        docker-compose down
        success "Services stopped"
        ;;
        
    "compose-logs")
        log "Showing Docker Compose logs..."
        docker-compose logs -f
        ;;
        
    "clean")
        log "Cleaning up Docker resources..."
        
        # Stop and remove container
        if docker ps -aq -f name=$CONTAINER_NAME | grep -q .; then
            docker stop $CONTAINER_NAME 2>/dev/null || true
            docker rm $CONTAINER_NAME 2>/dev/null || true
        fi
        
        # Remove image
        if docker images -q $IMAGE_NAME:$IMAGE_TAG | grep -q .; then
            docker rmi $IMAGE_NAME:$IMAGE_TAG
        fi
        
        # Clean up dangling images
        docker image prune -f
        
        success "Cleanup completed"
        ;;
        
    "help"|*)
        echo "HTTPS-to-HTTP Proxy Docker Management Script"
        echo ""
        echo "Usage: $0 [COMMAND]"
        echo ""
        echo "Commands:"
        echo "  build          Build Docker image"
        echo "  run            Run Docker container"
        echo "  stop           Stop and remove container"
        echo "  restart        Restart container"
        echo "  logs           Show container logs"
        echo "  shell          Open shell in container"
        echo "  push           Push image to registry (configure REGISTRY variable)"
        echo "  health         Check container health"
        echo "  compose-up     Start with Docker Compose"
        echo "  compose-down   Stop Docker Compose services"
        echo "  compose-logs   Show Docker Compose logs"
        echo "  clean          Clean up Docker resources"
        echo "  help           Show this help message"
        echo ""
        echo "Examples:"
        echo "  $0 build                    # Build the Docker image"
        echo "  $0 run                      # Run the container"
        echo "  $0 health                   # Check if the proxy is healthy"
        echo "  $0 compose-up               # Start with Docker Compose"
        ;;
esac
