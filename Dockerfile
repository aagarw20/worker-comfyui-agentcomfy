# AgentComfy Serverless Worker
# Based on runpod-workers/worker-comfyui with CUDA 12.8 for Blackwell GPUs
# Models baked in for fast cold starts, custom nodes from network volume at runtime

ARG BASE_IMAGE=nvidia/cuda:12.8.1-cudnn-runtime-ubuntu24.04

# Stage 1: Base image with ComfyUI + handler
FROM ${BASE_IMAGE} AS base

ARG COMFYUI_VERSION=latest

ENV DEBIAN_FRONTEND=noninteractive
ENV PIP_PREFER_BINARY=1
ENV PYTHONUNBUFFERED=1
ENV CMAKE_BUILD_PARALLEL_LEVEL=8

# Install system dependencies
RUN apt-get update && apt-get install -y \
    python3.12 \
    python3.12-venv \
    git \
    wget \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender1 \
    ffmpeg \
    openssh-server \
    && ln -sf /usr/bin/python3.12 /usr/bin/python \
    && ln -sf /usr/bin/pip3 /usr/bin/pip \
    && apt-get autoremove -y && apt-get clean -y && rm -rf /var/lib/apt/lists/*

# Install uv + create venv
RUN wget -qO- https://astral.sh/uv/install.sh | sh \
    && ln -s /root/.local/bin/uv /usr/local/bin/uv \
    && ln -s /root/.local/bin/uvx /usr/local/bin/uvx \
    && uv venv /opt/venv

ENV PATH="/opt/venv/bin:${PATH}"

# Install comfy-cli and ComfyUI
RUN uv pip install comfy-cli pip setuptools wheel
RUN /usr/bin/yes | comfy --workspace /comfyui install --version "${COMFYUI_VERSION}" --nvidia

# Upgrade PyTorch to CUDA 12.8 compatible version
RUN uv pip install --force-reinstall torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu128

WORKDIR /comfyui

# Network volume support
ADD src/extra_model_paths.yaml ./

WORKDIR /

# Install handler dependencies
RUN uv pip install runpod requests websocket-client

# Add handler and scripts
ADD src/start.sh src/network_volume.py handler.py test_input.json ./
RUN chmod +x /start.sh

ADD scripts/comfy-node-install.sh /usr/local/bin/comfy-node-install
RUN chmod +x /usr/local/bin/comfy-node-install

COPY scripts/comfy-manager-set-mode.sh /usr/local/bin/comfy-manager-set-mode
RUN chmod +x /usr/local/bin/comfy-manager-set-mode

ENV PIP_NO_INPUT=1

# Stage 2: Download WanVideo models
FROM base AS downloader

WORKDIR /comfyui

RUN mkdir -p models/diffusion_models models/text_encoders models/vae models/clip_vision

# WanVideo 2.2 Animate (Face Performance) - 32GB
RUN wget -q --show-progress -O models/diffusion_models/wan2.2_animate_14B_bf16.safetensors \
    https://huggingface.co/Wan-AI/Wan2.2-Animate-14B/resolve/main/diffusion_models/wan2.2_animate_14B_bf16.safetensors

# WanVideo 2.1 VACE (Animation + Video Restyle) - 32GB
RUN wget -q --show-progress -O models/diffusion_models/wan2.1_vace_14B_fp16.safetensors \
    https://huggingface.co/Wan-AI/Wan2.1-VACE-14B/resolve/main/diffusion_models/wan2.1_vace_14B_fp16.safetensors

# WanVideo 2.2 T2V Low Noise (Restyle) - 27GB
RUN wget -q --show-progress -O models/diffusion_models/wan2.2_t2v_low_noise_14B_fp16.safetensors \
    https://huggingface.co/Wan-AI/Wan2.2-T2V-14B/resolve/main/diffusion_models/wan2.2_t2v_low_noise_14B_fp16.safetensors

# Text encoder - 11GB
RUN wget -q --show-progress -O models/text_encoders/umt5-xxl-enc-bf16.safetensors \
    https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/text_encoders/umt5-xxl-enc-bf16.safetensors

# VAEs
RUN wget -q -O models/vae/wan2.2_vae.safetensors \
    https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors
RUN wget -q -O models/vae/Wan2_1_VAE_bf16.safetensors \
    https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/vae/wan_2.1_vae.safetensors

# CLIP Vision
RUN wget -q -O models/clip_vision/clip_vision_h.safetensors \
    https://huggingface.co/Comfy-Org/Wan_2.1_ComfyUI_repackaged/resolve/main/split_files/clip_vision/clip_vision_h.safetensors

# Stage 3: Final image
FROM base AS final

# Copy baked models from downloader
COPY --from=downloader /comfyui/models /comfyui/models

# Add our serverless start wrapper (will be overridden by volume version if present)
COPY serverless_start.sh /serverless_start.sh
RUN chmod +x /serverless_start.sh

CMD ["/start.sh"]
