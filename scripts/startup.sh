#!/bin/bash
set -e

# 1. Idempotency Check: Exit if already installed
if [ -f /usr/local/openvpn_as/etc/as.conf ]; then
    echo "OpenVPN Access Server is already installed. Exiting."
    exit 0
fi

echo "=== Starting OpenVPN Access Server Setup ==="

# 2. Update packages and install prerequisites
apt-get update -y
apt-get install -y curl jq iptables net-tools

# 3. Install OpenVPN Access Server
export OVPN_INIT_MANUAL=true
curl -fsS https://packages.openvpn.net/as/install.sh | bash -s -- --yes
apt-mark hold openvpn-as

# 4. Initialize OpenVPN AS in batch/unattended mode
/usr/bin/ovpn-init --gcp --batch --force

# 5. Wait for the CLI daemon (sacli) to become ready
echo "Waiting for OpenVPN API daemon..."
until /usr/local/openvpn_as/scripts/sacli status 2>/dev/null | grep -q '"api": "on"'; do
    sleep 2
done

# 6. Apply Network & Routing Configurations
SACLI="/usr/local/openvpn_as/scripts/sacli"

$SACLI --key "dnsproxy.mode" --value "always" ConfigPut
$SACLI --key "vpn.client.routing.reroute_dns" --value "true" ConfigPut
$SACLI --key "vpn.client.routing.reroute_gw" --value "true" ConfigPut
$SACLI --key "vpn.server.port_share.service" --value "admin" ConfigPut

# 7. Extract dynamic values passed via GCP Metadata
METADATA_URL="http://metadata.google.internal/computeMetadata/v1/instance/attributes"
ADMIN_PASSWORD=$(curl -s -H "Metadata-Flavor: Google" "$METADATA_URL/admin_password" || echo "")
CALLBACK_URL=$(curl -s -H "Metadata-Flavor: Google" "$METADATA_URL/callback_url" || echo "")
DEPLOYMENT_TOKEN=$(curl -s -H "Metadata-Flavor: Google" "$METADATA_URL/deployment_token" || echo "")

# Set the admin password if provided
if [ -n "$ADMIN_PASSWORD" ]; then
    echo "openvpn:$ADMIN_PASSWORD" | chpasswd
fi

# 8. Start the VPN Service
$SACLI start

# 9. Phone Home to TanStack Start Dashboard
PUBLIC_IP=$(curl -s -H "Metadata-Flavor: Google" http://metadata.google.internal/computeMetadata/v1/instance/network-interfaces/0/access-configs/0/external-ip)

if [ -n "$CALLBACK_URL" ] && [ -n "$DEPLOYMENT_TOKEN" ]; then
    echo "Reporting readiness back to dashboard..."
    curl -s -X POST "$CALLBACK_URL" \
        -H "Content-Type: application/json" \
        -d "{
            \"token\": \"$DEPLOYMENT_TOKEN\",
            \"status\": \"READY\",
            \"public_ip\": \"$PUBLIC_IP\",
            \"admin_url\": \"https://$PUBLIC_IP:943/admin\"
        }"
fi

echo "=== OpenVPN Access Server Setup Completed Successfully ==="