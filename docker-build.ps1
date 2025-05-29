# PowerShell script for Docker management on Windows
# HTTPS-to-HTTP Proxy Docker Management

param(
    [Parameter(Position=0)]
    [string]$Command = "help"
)

# Configuration
$ImageName = "https-to-http-proxy"
$ImageTag = "latest"
$ContainerName = "https-to-http-proxy"
$Registry = "" # Set your Docker registry here

# Colors for console output
function Write-Info($message) {
    Write-Host "[INFO] $message" -ForegroundColor Blue
}

function Write-Success($message) {
    Write-Host "[SUCCESS] $message" -ForegroundColor Green
}

function Write-Warning($message) {
    Write-Host "[WARNING] $message" -ForegroundColor Yellow
}

function Write-Error($message) {
    Write-Host "[ERROR] $message" -ForegroundColor Red
}

switch ($Command.ToLower()) {
    "build" {
        Write-Info "Building Docker image..."
        docker build -t "${ImageName}:${ImageTag}" .
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Docker image built successfully: ${ImageName}:${ImageTag}"
        } else {
            Write-Error "Failed to build Docker image"
            exit 1
        }
    }
    
    "run" {
        Write-Info "Running Docker container..."
        
        # Stop existing container if running
        $existingContainer = docker ps -q -f name=$ContainerName
        if ($existingContainer) {
            Write-Warning "Stopping existing container..."
            docker stop $ContainerName
            docker rm $ContainerName
        }
        
        # Run new container
        docker run -d `
            --name $ContainerName `
            --restart unless-stopped `
            -p 8080:8080 `
            -p 8443:8443 `
            -v "${PWD}/certs:/app/certs" `
            --env-file .env.docker `
            "${ImageName}:${ImageTag}"
            
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Container started: $ContainerName"
            Write-Info "HTTP Proxy: http://localhost:8080"
            Write-Info "HTTPS Proxy: https://localhost:8443"
            Write-Info "Health Check: http://localhost:8080/health"
        } else {
            Write-Error "Failed to start container"
            exit 1
        }
    }
    
    "stop" {
        Write-Info "Stopping Docker container..."
        $existingContainer = docker ps -q -f name=$ContainerName
        if ($existingContainer) {
            docker stop $ContainerName
            docker rm $ContainerName
            Write-Success "Container stopped and removed"
        } else {
            Write-Warning "Container not running"
        }
    }
    
    "logs" {
        Write-Info "Showing container logs..."
        docker logs -f $ContainerName
    }
    
    "shell" {
        Write-Info "Opening shell in container..."
        docker exec -it $ContainerName /bin/sh
    }
    
    "restart" {
        Write-Info "Restarting container..."
        docker restart $ContainerName
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Container restarted"
        } else {
            Write-Error "Failed to restart container"
        }
    }
    
    "push" {
        if ([string]::IsNullOrEmpty($Registry)) {
            Write-Error "Registry not configured. Please set Registry variable in this script."
            exit 1
        }
        
        $FullImageName = "$Registry${ImageName}:${ImageTag}"
        Write-Info "Tagging image for registry..."
        docker tag "${ImageName}:${ImageTag}" $FullImageName
        
        Write-Info "Pushing to registry..."
        docker push $FullImageName
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Image pushed to registry: $FullImageName"
        } else {
            Write-Error "Failed to push image"
            exit 1
        }
    }
    
    "health" {
        Write-Info "Checking container health..."
        $runningContainer = docker ps -q -f name=$ContainerName
        if ($runningContainer) {
            Write-Info "Container is running"
            Write-Info "Testing health endpoint..."
            try {
                $response = Invoke-WebRequest -Uri "http://localhost:8080/health" -UseBasicParsing -TimeoutSec 10
                if ($response.StatusCode -eq 200) {
                    Write-Success "Health check passed"
                } else {
                    Write-Error "Health check failed with status code: $($response.StatusCode)"
                    exit 1
                }
            } catch {
                Write-Error "Health check failed: $($_.Exception.Message)"
                exit 1
            }
        } else {
            Write-Error "Container is not running"
            exit 1
        }
    }
    
    "compose-up" {
        Write-Info "Starting services with Docker Compose..."
        docker-compose up -d
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Services started"
        } else {
            Write-Error "Failed to start services"
            exit 1
        }
    }
    
    "compose-down" {
        Write-Info "Stopping services with Docker Compose..."
        docker-compose down
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Services stopped"
        } else {
            Write-Error "Failed to stop services"
        }
    }
    
    "compose-logs" {
        Write-Info "Showing Docker Compose logs..."
        docker-compose logs -f
    }
    
    "clean" {
        Write-Info "Cleaning up Docker resources..."
        
        # Stop and remove container
        $existingContainer = docker ps -aq -f name=$ContainerName
        if ($existingContainer) {
            docker stop $ContainerName 2>$null
            docker rm $ContainerName 2>$null
        }
        
        # Remove image
        $existingImage = docker images -q "${ImageName}:${ImageTag}"
        if ($existingImage) {
            docker rmi "${ImageName}:${ImageTag}"
        }
        
        # Clean up dangling images
        docker image prune -f
        
        Write-Success "Cleanup completed"
    }
    
    default {
        Write-Host "HTTPS-to-HTTP Proxy Docker Management Script" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Usage: .\docker-build.ps1 [COMMAND]" -ForegroundColor White
        Write-Host ""
        Write-Host "Commands:" -ForegroundColor White
        Write-Host "  build          Build Docker image" -ForegroundColor Gray
        Write-Host "  run            Run Docker container" -ForegroundColor Gray
        Write-Host "  stop           Stop and remove container" -ForegroundColor Gray
        Write-Host "  restart        Restart container" -ForegroundColor Gray
        Write-Host "  logs           Show container logs" -ForegroundColor Gray
        Write-Host "  shell          Open shell in container" -ForegroundColor Gray
        Write-Host "  push           Push image to registry (configure Registry variable)" -ForegroundColor Gray
        Write-Host "  health         Check container health" -ForegroundColor Gray
        Write-Host "  compose-up     Start with Docker Compose" -ForegroundColor Gray
        Write-Host "  compose-down   Stop Docker Compose services" -ForegroundColor Gray
        Write-Host "  compose-logs   Show Docker Compose logs" -ForegroundColor Gray
        Write-Host "  clean          Clean up Docker resources" -ForegroundColor Gray
        Write-Host "  help           Show this help message" -ForegroundColor Gray
        Write-Host ""
        Write-Host "Examples:" -ForegroundColor White
        Write-Host "  .\docker-build.ps1 build                    # Build the Docker image" -ForegroundColor Gray
        Write-Host "  .\docker-build.ps1 run                      # Run the container" -ForegroundColor Gray
        Write-Host "  .\docker-build.ps1 health                   # Check if the proxy is healthy" -ForegroundColor Gray
        Write-Host "  .\docker-build.ps1 compose-up               # Start with Docker Compose" -ForegroundColor Gray
    }
}
