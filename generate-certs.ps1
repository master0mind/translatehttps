# PowerShell script to generate SSL certificates on Windows

# Create certs directory
if (!(Test-Path "certs")) {
    New-Item -ItemType Directory -Path "certs"
}

Write-Host "Generating SSL certificates..."

# Check for OpenSSL in common installation paths
$opensslPath = ""
if (Test-Path "C:\Program Files\OpenSSL-Win64\bin\openssl.exe") {
    $opensslPath = "C:\Program Files\OpenSSL-Win64\bin\openssl.exe"
} elseif (Test-Path "C:\OpenSSL-Win64\bin\openssl.exe") {
    $opensslPath = "C:\OpenSSL-Win64\bin\openssl.exe"
} else {
    try {
        & openssl version 2>$null
        $opensslPath = "openssl"
    } catch {
        Write-Host "OpenSSL not found. Please install OpenSSL from: https://slproweb.com/products/Win32OpenSSL.html" -ForegroundColor Red
        exit 1
    }
}

Write-Host "Using OpenSSL at: $opensslPath" -ForegroundColor Green

try {
    # Display OpenSSL version
    & $opensslPath version
    
    # Generate private key
    Write-Host "Generating private key..." -ForegroundColor Cyan
    & $opensslPath genrsa -out "certs/key.pem" 2048
    
    # Generate certificate
    Write-Host "Generating certificate..." -ForegroundColor Cyan
    & $opensslPath req -new -x509 -key "certs/key.pem" -out "certs/cert.pem" -days 365 -subj "/C=US/ST=Development/L=Localhost/O=HTTPS-to-HTTP-Proxy/CN=localhost"
    
    Write-Host "SSL certificates generated successfully in ./certs/" -ForegroundColor Green
    Write-Host "Note: These are self-signed certificates for development only." -ForegroundColor Yellow
    Write-Host "For production, use certificates from a trusted Certificate Authority." -ForegroundColor Yellow
    
    # Verify certificates were created
    if ((Test-Path "certs/cert.pem") -and (Test-Path "certs/key.pem")) {
        $certSize = (Get-Item "certs/cert.pem").Length
        $keySize = (Get-Item "certs/key.pem").Length
        Write-Host "Certificate size: $certSize bytes" -ForegroundColor Green
        Write-Host "Private key size: $keySize bytes" -ForegroundColor Green
    } else {
        Write-Host "Error: Certificate files were not created properly!" -ForegroundColor Red
        exit 1
    }
}
catch {
    Write-Host "Error generating certificates: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Please check OpenSSL installation and try again." -ForegroundColor Yellow
    exit 1
}
