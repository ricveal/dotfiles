#!/bin/bash

# A bash script to update a Cloudflare DNS A record with the external IP of the source machine
# Used to provide DDNS service for my home
# Needs the DNS record pre-creating on Cloudflare

# Environment:
#
# CLOUDFLARE_ZONE        zone that holds the record
# CLOUDFLARE_DNS_RECORD  A record to update
# CLOUDFLARE_API_TOKEN   API token scoped to Zone:Read and DNS:Edit on that zone

# Credentials come from the environment (e.g. with-secrets); stop before
# calling the API with an empty one
for var in CLOUDFLARE_ZONE CLOUDFLARE_DNS_RECORD CLOUDFLARE_API_TOKEN; do
  if [ -z "${!var:-}" ]; then
    echo "Missing $var: add it to the sops file and run this script through with-secrets" >&2
    exit 1
  fi
done

# Proxy - uncomment and provide details if using a proxy
#export https_proxy=http://<proxyuser>:<proxypassword>@<proxyip>:<proxyport>

# Cloudflare zone is the zone which holds the record
zone=${CLOUDFLARE_ZONE}
# dnsrecord is the A record which will be updated
dnsrecord=${CLOUDFLARE_DNS_RECORD}

auth="Authorization: Bearer ${CLOUDFLARE_API_TOKEN}"


# Get the current external IP address
ip=$(curl -s -X GET https://checkip.amazonaws.com)
if [ -z "$ip" ]; then
  echo "Could not read the public IP; nothing changed" >&2
  exit 1
fi

echo "Current IP is $ip"

# Exact match against the record's current A addresses
if host "$dnsrecord" 1.1.1.1 | awk '/has address/ {print $NF}' | grep -qxF "$ip"; then
  echo "$dnsrecord is currently set to $ip; no changes needed"
  exit
fi

# if here, the dns record needs updating

# get the zone id for the requested zone
zoneid=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones?name=$zone&status=active" \
  -H "$auth" \
  -H "Content-Type: application/json" | jq -r '{"result"}[] | .[0] | .id')

echo "Zoneid for $zone is $zoneid"

# get the dns record id
dnsrecordid=$(curl -s -X GET "https://api.cloudflare.com/client/v4/zones/$zoneid/dns_records?type=A&name=$dnsrecord" \
  -H "$auth" \
  -H "Content-Type: application/json" | jq -r '{"result"}[] | .[0] | .id')

echo "DNSrecordid for $dnsrecord is $dnsrecordid"

# update the record
curl -s -X PUT "https://api.cloudflare.com/client/v4/zones/$zoneid/dns_records/$dnsrecordid" \
  -H "$auth" \
  -H "Content-Type: application/json" \
  --data "{\"type\":\"A\",\"name\":\"$dnsrecord\",\"content\":\"$ip\",\"ttl\":1,\"proxied\":false}" | jq
