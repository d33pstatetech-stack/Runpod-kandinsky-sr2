# Kandinsky ImageSR 2.0 — RunPod Serverless Worker

ComfyUI custom nodes from [RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF](https://github.com/RealRebelAI/ComfyUI-Kandinsky-ImageSR2_GGUF)
packaged on RunPod's official `worker-comfyui` base image, with the models baked in:

- `kandinsky-imagesr-2.0-int8-convrot.safetensors` (~4.0 GB, INT8 ConvRot, the pack's recommended default)
  in `models/diffusion_models/`, from `NidAll/Kandinsky-ImageSR-2.0-ComfyUI` on Hugging Face
- `ae.safetensors` (FLUX.1 VAE, ~0.17 GB) in `models/vae/`, from `kandinskylab/Kandinsky-ImageSR-2.0`
  (same FLUX.1 VAE, bundled publicly there in diffusers format — ComfyUI converts it on load.
  The BFL FLUX.1-schnell repo is license-gated and would need an HF token at build time)

The upscaler is prompt-free and 1-step: load an image, get a 2x or 4x upscale.

## Deploy on RunPod Serverless

Either path works:

1. **GitHub integration (RunPod builds it):** RunPod console → Serverless → New Endpoint →
   Import Git Repository → pick this repo, branch `main`, Dockerfile at root.
2. **Prebuilt image (GitHub Actions builds it):** every push to `main` publishes
   `ghcr.io/d33pstatetech-stack/runpod-kandinsky-sr2:latest`. Create the endpoint from
   that container image. The GHCR package must be set to **Public** for RunPod to pull it
   without registry credentials (GitHub → Packages → package settings → Change visibility).

Recommended endpoint settings:

- GPU: 24 GB class (ADA_24 / RTX 4090) — the INT8 checkpoint also fits 16 GB
- Workers: min 0 (scale to zero), max 1–3
- Idle timeout: 5s–60s, FlashBoot on if available
- Container disk: 20 GB+ (image is ~14 GB)

## Call it

Queue a job:

```bash
curl -X POST https://api.runpod.ai/v2/<ENDPOINT_ID>/run \
  -H "Authorization: Bearer <RUNPOD_API_KEY>" \
  -H "Content-Type: application/json" \
  -d @test-request-2x.json
```

`test-request-2x.json` / `test-request-4x.json` in this repo contain a complete
`{"input": {"workflow": ..., "images": [...]}}` body — replace the base64
placeholder image with your own. The worker returns the upscaled image as base64.

Workflow knobs (node 4, `KandinskyImageSR2Upscale`):

- `upscale_factor`: `"2"` or `"4"`
- `creativity`: 0–8 (default 4; 0–3 most faithful for faces/text/logos)
- `overlap`: 0.25 default
- `tile_batch_size`: 1 on ≤16 GB GPUs, 2–4 on 24 GB+

## Notes

- Only the INT8 checkpoint is baked in. For the W4A8 (2.28 GB, 4 GB GPUs) or BF16
  (7.93 GB, full precision) variants, add a matching `wget` line in the Dockerfile
  from the same Hugging Face repo and change `model_name` in the workflows.
- Custom node code: GPL-3.0 (the node pack). Model: MIT (Kandinsky Lab). VAE: Apache-2.0.
