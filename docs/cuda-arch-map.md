# GPU → CUDA_ARCHS mapping

`CUDA_ARCHS` in a platform config is the GPU's compute capability
with the dot removed: capability 8.7 → `CUDA_ARCHS=87`, capability
10.3 → `CUDA_ARCHS=103`. Multiple values are semicolon separated
(cmake syntax), e.g. `"87;103"` — but per-platform snaps should pin
exactly one.

Source (NVIDIA official, snapshot 2026-08-28):
- https://developer.nvidia.com/cuda/gpus
- https://developer.nvidia.com/cuda/gpus/legacy

## Our fleet

| Device | GPU | Capability | CUDA_ARCHS |
|---|---|---|---|
| riverside / Jetson Orin family (AGX/NX/Nano) | Orin | 8.7 | 87 |
| GB300 (also DGX Station GB300) | GB300 | 10.3 | 103 |

## Data Center

| GPU | Capability | CUDA_ARCHS |
|---|---|---|
| GB10 (DGX Spark) | 12.1 | 121 |
| RTX PRO 6000 / 4500 Blackwell Server | 12.0 | 120 |
| GB300, B300 | 10.3 | 103 |
| GB200, B200 | 10.0 | 100 |
| GH200, H200, H100 | 9.0 | 90 |
| L4, L40, L40S | 8.9 | 89 |
| A40, A10, A16, A2 | 8.6 | 86 |
| A100, A30 | 8.0 | 80 |
| T4 | 7.5 | 75 |

## Jetson / Tegra

| Module | Capability | CUDA_ARCHS |
|---|---|---|
| Jetson T5000, T4000 (Thor) | 11.0 | 110 |
| Jetson AGX Orin, Orin NX, Orin Nano | 8.7 | 87 |
| Jetson AGX Xavier, Xavier NX | 7.2 | 72 |
| Jetson TX2 | 6.2 | 62 |
| Jetson Nano | 5.3 | 53 |

## Workstation / Consumer (recent)

| GPU | Capability | CUDA_ARCHS |
|---|---|---|
| RTX PRO Blackwell family, GeForce RTX 5090–5050 | 12.0 | 120 |
| RTX 6000–2000 Ada, GeForce RTX 4090–4050 | 8.9 | 89 |
| RTX A6000–A2000, GeForce RTX 3090 Ti–3050 | 8.6 | 86 |
| Quadro RTX 8000–2000, T1200–T400, RTX 2080 Ti–2060, TITAN RTX | 7.5 | 75 |
| V100, Quadro GV100, TITAN V | 7.0 | 70 |
| Pascal (P100/P40/P4, GTX 10xx, Quadro Pxxx) | 6.0/6.1 | 60/61 |
| Maxwell (M60/M40, GTX 9xx) | 5.0/5.2 | 50/52 |

Anything older (Kepler 3.x and earlier) is not supported by modern
CUDA toolkits (CUDA 12 dropped < 5.0); see the legacy page above if
one ever turns up.
