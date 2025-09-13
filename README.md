## RunPod Pod Creation Scripts (GraphQL + REST)

These scripts create RunPod pods with UDP port support. Defaults target EU-RO-1 with GPU `NVIDIA GeForce RTX 4090` and template `runpod-torch-v240`.

### Prerequisites

- `curl` and optionally `jq` for pretty JSON output
- A RunPod API key

### Get a RunPod API key

1. Sign in to your RunPod account.
2. Open the API Keys page (profile menu → API Keys) and create a new key.
3. Copy the key and keep it safe.

### Setup

1. Copy environment template and set your key:
   ```bash
   cp .env.example .env
   # edit .env and set RUNPOD_API_KEY
   ```
2. Ensure the default region is EU-RO-1 (required for UDP) and the template is `runpod-torch-v240` if you rely on defaults.

### Usage

- GraphQL (creates a pod named `udp-pod` by default):

  ```bash
  ./create_pod.sh \
    --name=udp-pod \
    --ports="8888/http,22/tcp,7777/udp,9999/udp"
  ```

- REST (creates a pod named `udp-pod-rest` by default):
  ```bash
  ./create_pod_rest.sh \
    --name=udp-pod-rest \
    --ports="8888/http,22/tcp,7777/udp,9999/udp"
  ```

Both scripts read `.env` in the repository root. You can override defaults with flags:

- `--name=...`
- `--ports="8888/http,22/tcp,7777/udp"`
- `--datacenter-id=EU-RO-1`
- `--gpu-type-id="NVIDIA GeForce RTX 4090"`
- `--template-id=runpod-torch-v240`
- `--image-name=repo:tag` (optional override)

### Notes

- EU-RO-1 is required to get UDP support.
- If a specific GPU or region is temporarily unavailable, retry or relax constraints.
- The GraphQL script targets `https://api.runpod.io/graphql`, REST uses `https://rest.runpod.io/v1/pods`.
