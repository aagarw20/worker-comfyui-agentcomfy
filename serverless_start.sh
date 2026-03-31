#!/bin/bash
# Serverless container start script
# Volume is at /runpod-volume instead of /workspace

echo "[serverless] Starting AgentComfy serverless worker..."

# Create /workspace symlink so all existing scripts/paths work unchanged
if [ ! -e /workspace ] || [ -L /workspace ]; then
    ln -sfn /runpod-volume /workspace
    echo "[serverless] Symlinked /workspace -> /runpod-volume"
fi

# Override the container's built-in ComfyUI with our volume's version
# Custom nodes
rm -rf /comfyui/custom_nodes
ln -sf /workspace/ComfyUI/custom_nodes /comfyui/custom_nodes
echo "[serverless] Linked custom nodes from volume"

# Models
rm -rf /comfyui/models
ln -sf /workspace/ComfyUI/models /comfyui/models
echo "[serverless] Linked models from volume"

# Input/output dirs
ln -sf /workspace/ComfyUI/input /comfyui/input 2>/dev/null
ln -sf /workspace/ComfyUI/output /comfyui/output 2>/dev/null

# Run our existing boot script (ramdisk + page cache + fast loader)
echo "[serverless] Running boot optimizations..."
bash /workspace/additional_params.sh

echo "[serverless] Boot complete, starting ComfyUI handler"
