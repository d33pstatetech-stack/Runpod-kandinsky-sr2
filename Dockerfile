# Kandinsky ImageSR 2.0 upscaler as a RunPod Serverless worker.
# Based on RunPod's official worker-comfyui (ComfyUI 0.34-era, CUDA 12.8).
# Adds:
#   - RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF custom nodes (pinned commit)
#   - kandinsky-imagesr-2.0-int8-convrot.safetensors (~4.0 GB, recommended default)
#     from NidAll/Kandinsky-ImageSR-2.0-ComfyUI on Hugging Face
#   - FLUX.1 VAE ae.safetensors (~0.17 GB) from kandinskylab/Kandinsky-ImageSR-2.0
#     (the BFL FLUX.1-schnell repo is license-gated on Hugging Face and needs a
#     token; Kandinsky's own release bundles the same FLUX.1 VAE publicly, in
#     diffusers format, which ComfyUI converts automatically on load)
FROM runpod/worker-comfyui:5.10.0-base-cuda12.8.1

# Custom nodes (the repo Jerry specified). Pinned to the commit checked 2026-11-28.
RUN cd /comfyui/custom_nodes && \
    git clone https://github.com/RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF.git && \
    cd ComfyUI-Kandinsky-ImageSR2_GGUF && \
    git checkout adc23b088984c164f899ebe3710a1e7092b80dde

# The nodes need comfy-kitchen >= 0.2.36 for the INT8/W4A8 fused CUDA paths.
# Recent ComfyUI already depends on comfy-kitchen; this makes the floor explicit.
RUN pip install --no-cache-dir -U "comfy-kitchen>=0.2.36"

# Models baked into the image so workers cold-start ready (no network volume needed).
RUN wget -q -O /comfyui/models/diffusion_models/kandinsky-imagesr-2.0-int8-convrot.safetensors \
    https://huggingface.co/NidAll/Kandinsky-ImageSR-2.0-ComfyUI/resolve/main/kandinsky-imagesr-2.0-int8-convrot.safetensors

RUN wget -q -O /comfyui/models/vae/ae.safetensors \
    https://huggingface.co/kandinskylab/Kandinsky-ImageSR-2.0/resolve/main/vae/diffusion_pytorch_model.safetensors

# Ready-made API workflows (2x and 4x) shipped for reference/testing.
COPY workflows/ /workflows/
