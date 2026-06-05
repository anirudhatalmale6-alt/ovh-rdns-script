#!/bin/bash
# OVH rDNS Setup Script
# Reads IP + hostname pairs from rdns file and sets rDNS via OVH API
# 5 second pause between each request

BEARER="eyJhbGciOiJFZERTQSIsImtpZCI6IkVGNThFMkUxMTFBODNCREFEMDE4OUUzMzZERTk3MDhFNjRDMDA4MDEiLCJraW5kIjoib2F1dGgyIiwidHlwIjoiSldUIn0.eyJBY2Nlc3NUb2tlbiI6IjY2ZmVhYmMwNzExZDMxZmQ3NGZjNDIxZmQ0YTY4MDJhNmJhYWQyMWRiODc5YWQ5YmZiODEzYWEyYTUxMWJiYmIiLCJpYXQiOjE3ODA2OTEzMTB9.UkHzrYcy3vmrVLgLgffuWhnVMYlpHZpBeJN6adjHVxIHPKl_eDWaCq7p1ezKM3ejdN5zVOviuepevZDYwYCtAQ"
API_URL="https://api.eu.ovhcloud.com/v1/ip"
RDNS_FILE="rdns_060526.txt"
LOG_FILE="rdns_results.log"

echo "=== OVH rDNS Setup - $(date) ===" | tee "$LOG_FILE"
echo "Processing $(wc -l < "$RDNS_FILE") entries..." | tee -a "$LOG_FILE"
echo "" | tee -a "$LOG_FILE"

COUNT=0
SUCCESS=0
FAIL=0

while IFS=$'\t' read -r IP HOSTNAME; do
    # Strip carriage returns
    IP=$(echo "$IP" | tr -d '\r')
    HOSTNAME=$(echo "$HOSTNAME" | tr -d '\r' | tr -d ' ')
    # Skip empty lines
    [ -z "$IP" ] && continue

    COUNT=$((COUNT + 1))

    # Use bare IP (no /32)
    IP_ENCODED="${IP}"

    echo -n "[$COUNT] $IP -> $HOSTNAME ... " | tee -a "$LOG_FILE"

    # DELETE existing rDNS first (ignore errors)
    curl -s -X DELETE "${API_URL}/${IP_ENCODED}/reverse/${IP_ENCODED}" \
        -H "accept: application/json" \
        -H "authorization: Bearer ${BEARER}" > /dev/null 2>&1

    sleep 2

    # POST new rDNS
    RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${API_URL}/${IP_ENCODED}/reverse" \
        -H "accept: application/json" \
        -H "authorization: Bearer ${BEARER}" \
        -H "content-type: application/json" \
        -d "{\"ipReverse\":\"${IP}\",\"reverse\":\"${HOSTNAME}\"}")

    HTTP_CODE=$(echo "$RESPONSE" | tail -1)
    BODY=$(echo "$RESPONSE" | head -n -1)

    if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "201" ]; then
        echo "OK ($HTTP_CODE)" | tee -a "$LOG_FILE"
        SUCCESS=$((SUCCESS + 1))
    else
        echo "FAIL ($HTTP_CODE): $BODY" | tee -a "$LOG_FILE"
        FAIL=$((FAIL + 1))
    fi

    # Wait 5 seconds between requests
    sleep 5

done < "$RDNS_FILE"

echo "" | tee -a "$LOG_FILE"
echo "=== DONE ===" | tee -a "$LOG_FILE"
echo "Total: $COUNT | Success: $SUCCESS | Failed: $FAIL" | tee -a "$LOG_FILE"
