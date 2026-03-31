#!/bin/bash
# Start Qwen3.5-35B-A3B main model server

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
MODEL_PATH="${ROOT_DIR}/models/Qwen3.5-35B-A3B-GGUF/Qwen_Qwen3.5-35B-A3B-Q4_K_M.gguf"
LLAMA_SERVER="${LLAMA_CPP_PATH:-/usr/local/bin}/llama-server"
PORT=9999
LOG_FILE="/tmp/llama-main.log"

# Kill existing instance
pkill -f "llama-server.*${PORT}" 2>/dev/null
sleep 2

echo "Starting Qwen3.5-35B-A3B 128k server on port ${PORT}..."

nohup ${LLAMA_SERVER} \
    -m "${MODEL_PATH}" \
    -c 131072 \
    --host 0.0.0.0 \
    --port ${PORT} \
    -ngl 99 \
    --threads 16 \
    --cache-type-k q8_0 \
    --parallel 1 \
    --jinja \
    > "${LOG_FILE}" 2>&1 &

sleep 10

if curl -s http://127.0.0.1:${PORT}/health | grep -q "ok"; then
    echo "✅ Server started successfully!"
    echo "   Endpoint: http://0.0.0.0:${PORT}/v1"
    echo "   Log: ${LOG_FILE}"
else
    echo "❌ Failed to start. Check ${LOG_FILE}"
    exit 1
fi
