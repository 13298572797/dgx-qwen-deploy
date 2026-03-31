#!/bin/bash
# Stop all llama-server instances

echo "Stopping llama-server instances..."
pkill -9 -f llama-server

sleep 2

if pgrep -f llama-server > /dev/null; then
    echo "⚠️ Some processes still running:"
    pgrep -a llama-server
else
    echo "✅ All stopped."
fi
