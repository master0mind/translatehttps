# PowerShell script to start and test the HTTPS-to-HTTP proxy

Write-Host "Starting HTTPS-to-HTTP Proxy..." -ForegroundColor Green

# Function to check if a port is in use
function Test-Port {
    param([int]$Port)
    try {
        $connection = New-Object System.Net.Sockets.TcpClient
        $connection.Connect("localhost", $Port)
        $connection.Close()
        return $true
    }
    catch {
        return $false
    }
}

# Check if required ports are available
$httpPort = 8080
$httpsPort = 8443

if (Test-Port $httpPort) {
    Write-Host "Warning: Port $httpPort is already in use" -ForegroundColor Yellow
}

if (Test-Port $httpsPort) {
    Write-Host "Warning: Port $httpsPort is already in use" -ForegroundColor Yellow
}

# Start the proxy server in background
Write-Host "Starting proxy server..." -ForegroundColor Cyan
$proxyProcess = Start-Process -FilePath "node" -ArgumentList "server.js" -NoNewWindow -PassThru

# Wait a moment for server to start
Start-Sleep -Seconds 3

# Test if server is running
try {
    $response = Invoke-RestMethod -Uri "http://localhost:$httpPort/health" -Method GET
    Write-Host "✓ Proxy server is running successfully!" -ForegroundColor Green
    Write-Host "Health check response: $($response | ConvertTo-Json -Compress)" -ForegroundColor Cyan
    
    Write-Host "`nProxy endpoints available:" -ForegroundColor Yellow
    Write-Host "  HTTP:  http://localhost:$httpPort" -ForegroundColor White
    Write-Host "  HTTPS: https://localhost:$httpsPort" -ForegroundColor White
    
    Write-Host "`nUsage examples:" -ForegroundColor Yellow
    Write-Host "  To HTTP:  POST http://localhost:$httpPort/to-http/api/endpoint" -ForegroundColor White
    Write-Host "  To HTTPS: POST https://localhost:$httpsPort/to-https/webhook/id" -ForegroundColor White
    
    Write-Host "`nPress Ctrl+C to stop the proxy server" -ForegroundColor Magenta
    
    # Keep the script running until user interrupts
    try {
        while ($true) {
            Start-Sleep -Seconds 1
        }
    }
    catch {
        Write-Host "`nShutting down proxy server..." -ForegroundColor Yellow
    }
}
catch {
    Write-Host "✗ Failed to start proxy server" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    # Clean up: stop the proxy process
    if ($proxyProcess -and !$proxyProcess.HasExited) {
        Write-Host "Stopping proxy server..." -ForegroundColor Yellow
        $proxyProcess.Kill()
        $proxyProcess.WaitForExit(5000)
        Write-Host "Proxy server stopped." -ForegroundColor Green
    }
}
