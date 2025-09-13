#!/usr/bin/env bash
set -euo pipefail

# Resolve repo root (script will be moved to repo root)
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load environment variables from .env if present (exports all)
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck source=/dev/null
  . "$ROOT_DIR/.env"
  set +a
fi

# Configuration (env defaults, overridable via CLI flags below)
API_KEY="${RUNPOD_API_KEY:-${RUNPOD_DEV_KEY:-}}"
REST_URL="${RUNPOD_REST_URL:-https://rest.runpod.io/v1/pods}"

PORTS="${RUNPOD_PORTS:-8888/http,22/tcp,9999/udp}"
POD_NAME="${RUNPOD_POD_NAME:-udp-pod-rest}"
DATACENTER_ID="${RUNPOD_DATACENTER_ID:-EU-RO-1}"
GPU_TYPE_ID="${RUNPOD_GPU_TYPE_ID:-NVIDIA GeForce RTX 4090}"
GPU_COUNT="${RUNPOD_GPU_COUNT:-1}"
CONTAINER_DISK_GB="${RUNPOD_CONTAINER_DISK_GB:-20}"
VOLUME_GB="${RUNPOD_VOLUME_GB:-20}"
MIN_MEMORY_GB="${RUNPOD_MIN_MEMORY_GB:-30}"
MIN_VCPU="${RUNPOD_MIN_VCPU:-16}"
TEMPLATE_ID="${RUNPOD_TEMPLATE_ID:-runpod-torch-v240}"
IMAGE_NAME="${RUNPOD_IMAGE_NAME:-}"
CLOUD_TYPE="${RUNPOD_CLOUD_TYPE:-SECURE}"

# Simple argument parsing (override common settings)
for arg in "$@"; do
  case "$arg" in
    --name=*)
      POD_NAME="${arg#*=}"
      ;;
    --ports=*)
      PORTS="${arg#*=}"
      ;;
    --gpu-type-id=*)
      GPU_TYPE_ID="${arg#*=}"
      ;;
    --datacenter-id=*)
      DATACENTER_ID="${arg#*=}"
      ;;
    --template-id=*)
      TEMPLATE_ID="${arg#*=}"
      ;;
    --image-name=*)
      IMAGE_NAME="${arg#*=}"
      ;;
    --help|-h)
      echo "Usage: $0 [--name=udp-pod-rest] [--ports=\"8888/http,22/tcp,9999/udp\"] [--gpu-type-id=\"NVIDIA GeForce RTX 4090\"] [--datacenter-id=EU-RO-1] [--template-id=runpod-torch-v240] [--image-name=repo:tag]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      echo "Use --help for usage." >&2
      exit 1
      ;;
  esac
done

if [ -z "$API_KEY" ]; then
  echo "Error: RUNPOD_API_KEY (or RUNPOD_DEV_KEY) is not set in $ROOT_DIR/.env" >&2
  exit 1
fi

# Convert comma-separated PORTS -> JSON array using jq for safety if available
if command -v jq >/dev/null 2>&1; then
  IFS=',' read -r -a ports_array <<< "$PORTS"
  PORTS_JSON=$(printf '%s\n' "${ports_array[@]}" | sed 's/^ *//;s/ *$//' | jq -R . | jq -s .)
else
  # Fallback simple JSON array construction
  IFS=',' read -r -a ports_array <<< "$PORTS"
  PORTS_JSON="["
  for i in "${!ports_array[@]}"; do
    port_trimmed="${ports_array[$i]## }"; port_trimmed="${port_trimmed%% }"
    PORTS_JSON+="\"${port_trimmed//\"/\\\"}\""
    if [ "$i" -lt $((${#ports_array[@]} - 1)) ]; then
      PORTS_JSON+=",";
    fi
  done
  PORTS_JSON+="]"
fi

# Perform REST request using heredoc to avoid escaping issues
RESPONSE="$(curl -sS -X POST \
  -H 'content-type: application/json' \
  -H "Authorization: Bearer ${API_KEY}" \
  --url "$REST_URL" \
  --data @- <<JSON || true
{
  "name": "${POD_NAME}",
  "gpuCount": ${GPU_COUNT},
  "gpuTypeIds": ["${GPU_TYPE_ID}"],
  "dataCenterIds": ["${DATACENTER_ID}"],
  "templateId": "${TEMPLATE_ID}",
  "imageName": "${IMAGE_NAME}",
  "containerDiskInGb": ${CONTAINER_DISK_GB},
  "volumeInGb": ${VOLUME_GB},
  "ports": ${PORTS_JSON}
}
JSON
)"

# Print response (pretty if jq is available)
if command -v jq >/dev/null 2>&1; then
  echo "$RESPONSE" | jq .
else
  echo "$RESPONSE"
fi

# Extract created pod id if present
if command -v jq >/dev/null 2>&1; then
  POD_ID="$(echo "$RESPONSE" | jq -r '.id // .data.id // empty')"
  if [ -n "$POD_ID" ]; then
    echo "Created pod id: $POD_ID"
    exit 0
  fi
  # If errors is an array
  if echo "$RESPONSE" | jq -e '.errors and (.errors | length > 0)' >/dev/null 2>&1; then
    echo "REST API errors detected:" >&2
    echo "$RESPONSE" | jq '.errors' >&2
    exit 1
  fi
  # If message-based error
  if echo "$RESPONSE" | jq -e '.message // empty' >/dev/null 2>&1; then
    echo "REST API error:" >&2
    echo "$RESPONSE" | jq '.message' >&2
    exit 1
  fi
fi


