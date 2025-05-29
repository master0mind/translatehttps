#!/bin/bash

# Create certs directory
mkdir -p certs

# Generate private key
openssl genrsa -out certs/key.pem 2048

# Generate certificate
openssl req -new -x509 -key certs/key.pem -out certs/cert.pem -days 365 -subj "/C=US/ST=State/L=City/O=Organization/CN=localhost"

echo "SSL certificates generated in ./certs/"
echo "Note: These are self-signed certificates for development only."
echo "For production, use certificates from a trusted Certificate Authority."
