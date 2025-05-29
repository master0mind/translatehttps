# PowerShell script to help set up n8n certificates for the proxy

Write-Host "=== n8n Certificate Setup for HTTPS-to-HTTP Proxy ===" -ForegroundColor Green
Write-Host ""

# Create n8n certs directory if it doesn't exist
$n8nCertsDir = ".\certs\n8n"
if (!(Test-Path $n8nCertsDir)) {
    New-Item -ItemType Directory -Path $n8nCertsDir -Force
    Write-Host "✓ Created directory: $n8nCertsDir" -ForegroundColor Green
}

Write-Host "This script will help you copy your n8n certificates to the proxy." -ForegroundColor Cyan
Write-Host ""
Write-Host "Common n8n certificate locations:" -ForegroundColor Yellow
Write-Host "  - ~/.n8n/ssl/ (Linux/Mac)"
Write-Host "  - %USERPROFILE%\.n8n\ssl\ (Windows)"
Write-Host "  - Docker volume: /home/node/.n8n/ssl/"
Write-Host "  - Custom location specified in n8n config"
Write-Host ""

# Function to copy certificate files
function Copy-CertificateFile {
    param(
        [string]$SourcePath,
        [string]$DestinationName
    )
    
    if (Test-Path $SourcePath) {
        $destination = Join-Path $n8nCertsDir $DestinationName
        Copy-Item $SourcePath $destination -Force
        Write-Host "✓ Copied: $SourcePath → $destination" -ForegroundColor Green
        return $true
    } else {
        Write-Host "✗ Not found: $SourcePath" -ForegroundColor Red
        return $false
    }
}

# Check common n8n certificate locations
Write-Host "Checking common n8n certificate locations..." -ForegroundColor Cyan

$commonPaths = @(
    @{
        cert = "$env:USERPROFILE\.n8n\ssl\cert.pem"
        key = "$env:USERPROFILE\.n8n\ssl\key.pem"
        location = "User profile .n8n folder"
    },
    @{
        cert = "$env:USERPROFILE\.n8n\ssl\certificate.pem"
        key = "$env:USERPROFILE\.n8n\ssl\private.key"
        location = "User profile .n8n folder (alternative names)"
    },
    @{
        cert = ".\ssl\cert.pem"
        key = ".\ssl\key.pem"
        location = "Current directory ssl folder"
    }
)

$foundCerts = $false

foreach ($path in $commonPaths) {
    if ((Test-Path $path.cert) -and (Test-Path $path.key)) {
        Write-Host ""
        Write-Host "Found n8n certificates in: $($path.location)" -ForegroundColor Green
        
        $response = Read-Host "Copy these certificates? (y/n)"
        if ($response -eq 'y' -or $response -eq 'Y') {
            Copy-CertificateFile $path.cert "cert.pem"
            Copy-CertificateFile $path.key "key.pem"
            $foundCerts = $true
            break
        }
    }
}

if (-not $foundCerts) {
    Write-Host ""
    Write-Host "No certificates found in common locations." -ForegroundColor Yellow
    Write-Host "Please manually copy your n8n certificates to: $n8nCertsDir" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Required files:" -ForegroundColor Yellow
    Write-Host "  - cert.pem (or certificate.pem, server.crt, etc.)"
    Write-Host "  - key.pem (or private.key, server.key, etc.)"
    Write-Host ""
    
    $manualPath = Read-Host "Enter the path to your n8n certificate file (or press Enter to skip)"
    if ($manualPath -and (Test-Path $manualPath)) {
        Copy-CertificateFile $manualPath "cert.pem"
        
        $keyPath = Read-Host "Enter the path to your n8n private key file"
        if ($keyPath -and (Test-Path $keyPath)) {
            Copy-CertificateFile $keyPath "key.pem"
            $foundCerts = $true
        }
    }
}

# List files in n8n certs directory
Write-Host ""
Write-Host "Current files in $n8nCertsDir :" -ForegroundColor Cyan
if (Test-Path $n8nCertsDir) {
    $files = Get-ChildItem $n8nCertsDir
    if ($files.Count -gt 0) {
        foreach ($file in $files) {
            Write-Host "  - $($file.Name)" -ForegroundColor White
        }
    } else {
        Write-Host "  (empty)" -ForegroundColor Gray
    }
} else {
    Write-Host "  (directory not found)" -ForegroundColor Red
}

Write-Host ""
if ($foundCerts) {
    Write-Host "✅ Certificate setup complete!" -ForegroundColor Green
    Write-Host "The proxy will now use your n8n certificates." -ForegroundColor Green
} else {
    Write-Host "⚠️  No certificates were copied." -ForegroundColor Yellow
    Write-Host "The proxy will use self-signed certificates instead." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "To start the proxy with your certificates, run:" -ForegroundColor Cyan
Write-Host "  npm start" -ForegroundColor White
Write-Host ""
