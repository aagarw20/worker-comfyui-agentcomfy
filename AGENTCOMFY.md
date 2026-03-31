# AgentComfy Serverless Worker

Custom RunPod serverless worker for AgentComfy video generation pipeline.

## What's different from upstream worker-comfyui

- **CUDA 12.8** base image (Blackwell GPU support — RTX PRO 6000)
- **PyTorch with CUDA 12.8** (compatible with sm_120 compute capability)
- **WanVideo models baked in** (~105GB):
  - wan2.2_animate_14B_bf16.safetensors (Face Performance)
  - wan2.1_vace_14B_fp16.safetensors (Animation + Video Restyle)
  - wan2.2_t2v_low_noise_14B_fp16.safetensors (Restyle)
  - umt5-xxl-enc-bf16.safetensors (Text encoder)
  - wan2.2_vae + Wan2_1_VAE (VAE)
  - clip_vision_h.safetensors (CLIP Vision)

## Runtime setup (from network volume)

At container start, `serverless_start.sh` symlinks from the network volume:
- Custom nodes (modified WanVideoWrapper, fast_loader, etc.)
- LoRAs (character LoRAs, distill LoRAs)
- Project data, inputs, outputs
- Ramdisk boot script for fast model loading

## Deploy

1. Push this repo to GitHub
2. In RunPod Dashboard → Serverless → New Endpoint
3. Select "Custom Docker Image" → point to this repo
4. Attach network volume
5. GPU: RTX PRO 6000
6. Start command: `bash /runpod-volume/serverless_start.sh && /start.sh`
