#!/bin/bash
# Start bge-m3 embedding server

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
MODEL_PATH="${ROOT_DIR}/models/bge-m3-gguf/bge-m3-f16.gguf"
LLAMA_SERVER="${LLAMA_CPP_PATH:-/usr/local/bin}/llama-server"
PORT=9998
LOG_FILE="/tmp/llama-embed.log"

# Kill existing instance
pkill -f "llama-server.*${PORT}" 2>/dev/null
sleep 2

echo "Starting bge-m3 embedding server on port ${PORT}..."

nohup ${LLAMA_SERVER} \
    -m "${MODEL_PATH}" \
    --host 0.0.0.0 \
    --port ${PORT} \
    -ngl 99 \
    --threads 4 \
    --embeddings \
    --pooling mean \
    > "${LOG_FILE}" 2>&1 &

sleep 5

if curl -s http://127.0.0.1:${PORT}/health | grep -q "ok"; then
    echo "✅ Embedding server started!"
    echo "   Endpoint: http://0.0.0.0:${PORT}/v1"
    echo "   Log: ${LOG_FILE}"
else
    echo "❌ Failed to start. Check ${LOG_FILE}"
    exit 1
fi
