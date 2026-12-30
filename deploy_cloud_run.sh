#!/usr/bin/env bash
# Deploy Spotify MCP Server independently to Google Cloud Run
set -e

SERVICE_NAME="spotify-mcp-server"
REGION="${GCP_REGION:-asia-southeast1}"

echo "=================================================="
echo "Deploying ${SERVICE_NAME} to Google Cloud Run"
echo "Region: ${REGION}"
echo "=================================================="

# Optional Spotify credentials from local .env if present
ENV_VARS="MCP_TRANSPORT=sse"

if [ -f ".env" ]; then
  CLIENT_ID=$(grep -E "^SPOTIPY_CLIENT_ID=" .env | cut -d '=' -f2- | tr -d '"' | tr -d "'" || true)
  CLIENT_SECRET=$(grep -E "^SPOTIPY_CLIENT_SECRET=" .env | cut -d '=' -f2- | tr -d '"' | tr -d "'" || true)
  REFRESH_TOKEN=$(grep -E "^SPOTIPY_REFRESH_TOKEN=" .env | cut -d '=' -f2- | tr -d '"' | tr -d "'" || true)

  if [ -n "$CLIENT_ID" ]; then
    ENV_VARS="${ENV_VARS},SPOTIPY_CLIENT_ID=${CLIENT_ID}"
  fi
  if [ -n "$CLIENT_SECRET" ]; then
    ENV_VARS="${ENV_VARS},SPOTIPY_CLIENT_SECRET=${CLIENT_SECRET}"
  fi
  if [ -n "$REFRESH_TOKEN" ]; then
    ENV_VARS="${ENV_VARS},SPOTIPY_REFRESH_TOKEN=${REFRESH_TOKEN}"
  fi
fi

gcloud run deploy "${SERVICE_NAME}" \
  --source . \
  --region "${REGION}" \
  --allow-unauthenticated \
  --memory=512Mi \
  --cpu=1 \
  --min-instances=0 \
  --max-instances=2 \
  --set-env-vars="${ENV_VARS}"

SERVICE_URL=$(gcloud run services describe "${SERVICE_NAME}" --region "${REGION}" --format 'value(status.url)' 2>/dev/null || true)

echo "=================================================="
echo "Deployment Complete!"
echo "Service Base URL: ${SERVICE_URL}"
echo "SSE Endpoint URL: ${SERVICE_URL}/sse"
echo "Health Check:     ${SERVICE_URL}/health"
echo "=================================================="
