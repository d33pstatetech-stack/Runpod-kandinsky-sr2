# Kandinsky ImageSR 2.0 upscaler as a RunPod Serverless worker.
# Based on RunPod's official worker-comfyui. Its pinned ComfyUI (0.34.0) is too
# old for these nodes: the pack imports comfy.storage and other modules that
# only exist in newer ComfyUI, so on the stock base the pack fails to load and
# ComfyUI reports the node types as missing. This Dockerfile therefore upgrades
# ComfyUI in the workspace to a current release and mirrors its dependencies
# into the launch venv (/opt/venv) the same way the base image does.
# Adds:
#   - RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF custom nodes (pinned commit)
#   - kandinsky-imagesr-2.0-int8-convrot.safetensors (~4.0 GB, recommended default)
#     from NidAll/Kandinsky-ImageSR-2.0-ComfyUI on Hugging Face
#   - FLUX.1 VAE ae.safetensors (~0.17 GB) from kandinskylab/Kandinsky-ImageSR-2.0
#     (the BFL FLUX.1-schnell repo is license-gated on Hugging Face and needs a
#     token; Kandinsky's own release bundles the same FLUX.1 VAE publicly, in
#     diffusers format, which ComfyUI converts automatically on load)
FROM runpod/worker-comfyui:5.10.0-base-cuda12.8.1

ARG COMFYUI_VERSION=0.46.4

# Upgrade ComfyUI (same comfy-cli the base used). comfy-cli refuses to install
# over an existing workspace, so move the old one aside first, install fresh,
# and keep the base image's extra_model_paths.yaml (network-volume paths).
RUN mv /comfyui /comfyui-old && \
    /usr/bin/yes | comfy --workspace /comfyui install --version "${COMFYUI_VERSION}" --cuda-version "12.8" --nvidia && \
    (cp -n /comfyui-old/extra_model_paths.yaml /comfyui/extra_model_paths.yaml || true) && \
    rm -rf /comfyui-old

# Mirror the new ComfyUI's dependencies into /opt/venv (the venv start.sh
# launches ComfyUI with), following the base image's recipe: torch cu128
# first so PyPI does not pull a CUDA 13 build, then ComfyUI's requirements,
# then the transformers / huggingface-hub pins the base image applies.
RUN uv pip install torch==2.11.0 torchvision==0.26.0 torchaudio==2.11.0 \
      --index-url https://download.pytorch.org/whl/cu128 \
    && uv pip install -r /comfyui/requirements.txt \
    && uv pip install "transformers>=4.50.3,<5" "huggingface-hub<1.0"

# Custom nodes (the repo Jerry specified). Pinned to the commit checked 2026-11-28.
RUN cd /comfyui/custom_nodes && \
    git clone https://github.com/RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF.git && \
    cd ComfyUI-Kandinsky-ImageSR2_GGUF && \
    git checkout adc23b088984c164f899ebe3710a1e7092b80dde

# The nodes need comfy-kitchen >= 0.2.36 for the INT8/W4A8 fused CUDA paths.
# Recent ComfyUI already depends on comfy-kitchen; this makes the floor explicit.
RUN uv pip install -U "comfy-kitchen>=0.2.36"

# Models baked into the image so workers cold-start ready (no network volume needed).
RUN wget -q -O /comfyui/models/diffusion_models/kandinsky-imagesr-2.0-int8-convrot.safetensors \
    https://huggingface.co/NidAll/Kandinsky-ImageSR-2.0-ComfyUI/resolve/main/kandinsky-imagesr-2.0-int8-convrot.safetensors

RUN wget -q -O /comfyui/models/vae/ae.safetensors \
    https://huggingface.co/kandinskylab/Kandinsky-ImageSR-2.0/resolve/main/vae/diffusion_pytorch_model.safetensors

# Build-time smoke test (same one the base image runs): start ComfyUI on CPU so
# a node pack that fails to import fails the build here instead of at runtime.
RUN cd /comfyui && timeout 600 python main.py --quick-test-for-ci --cpu

# Ready-made API workflows (2x and 4x) shipped for reference/testing.
COPY workflows/ /workflows/
