{ pkgs, ... }:
let
  # Models are read straight out of the ollama docker volume, so nothing is
  # downloaded twice. The blob names are the GGUF layer digests from
  # /root/.ollama/models/manifests/registry.ollama.ai/library/<model>/<tag>.
  blobs = "/root/.ollama/models/blobs";
  qwen3Coder30b =
    "${blobs}/sha256-"
    + "1194192cf2a187eb02722edcc3f77b11d21f537048ce04b67ccf8ba78863006a";
  qwen3_8b =
    "${blobs}/sha256-"
    + "a3de86cd1c132c822487ededd47a324c50491393e6565cd14bafa40d0b8e686f";
  # Downloaded straight from Hugging Face (ggml-org/gpt-oss-120b-GGUF),
  # since ollama never had it. 117B total, 5B active: the experts live
  # in system RAM and --fit keeps attention on the GPU.
  gptOss120b = "/models/gpt-oss-120b-MXFP4.gguf";

  # Router mode loads one preset at a time and swaps on request, like
  # ollama. No n-gpu-layers or n-cpu-moe: --fit picks them per context
  # size, leaving the default 1 GiB for the desktop: at 256 MiB the Mind
  # window (Chromium on Wayland) flickered whenever a model was loaded.
  # A model sleeps after 5 idle minutes, as it did under ollama, instead
  # of holding about 6.5 GB of VRAM until the next request.
  # Numbers from the 2026-11-16 bench (x16 link), at the 256 MiB margin:
  #   qwen3-coder-64k   ~1100 tok/s prompt, ~29 tok/s generation
  #   qwen3-coder-128k  ~1000 tok/s prompt, ~21 tok/s generation
  #   qwen3-8b-16k      ~2500 tok/s prompt, ~73 tok/s generation
  # Going past those sizes spills to the CPU fast (the 8B at 32k drops
  # to ~29 tok/s).
  common = ''
    cache-type-k = q8_0
    cache-type-v = q8_0
    flash-attn = on
    fit-target = 1024
    sleep-idle-seconds = 300
  '';
  coder = ''
    model = ${qwen3Coder30b}
    ubatch-size = 2048
    batch-size = 2048
    threads = 16
  '' + common;
  # Bench 2026-11-17, all experts in RAM (moving 4 layers of them to
  # the GPU needs 8 GB and fails). Generation at 28k tokens deep:
  #   gpt-oss-120b-64k   ~400 tok/s prompt, ~11 tok/s (18 when shallow)
  #   gpt-oss-120b-128k  ~390 tok/s prompt, ~8 tok/s
  gptOss = ''
    model = ${gptOss120b}
    ubatch-size = 2048
    batch-size = 2048
    threads = 16
  '' + common;
  # Mounted by store path: an /etc entry is a symlink into /nix/store,
  # which does not exist inside the container.
  presets = pkgs.writeText "llama-server-presets.ini" ''
    [qwen3-coder-64k]
    ctx-size = 65536
    ${coder}
    [qwen3-coder-128k]
    ctx-size = 131072
    ${coder}
    [gpt-oss-120b-64k]
    ctx-size = 65536
    ${gptOss}
    [gpt-oss-120b-128k]
    ctx-size = 131072
    ${gptOss}
    [qwen3-8b-16k]
    model = ${qwen3_8b}
    ctx-size = 16384
    ${common}
  '';
in
{
  virtualisation.oci-containers.backend = "docker";
  virtualisation.oci-containers.containers.llama-server = {
    # Pinned: the full-cuda tag moves daily and router mode is new.
    image = "ghcr.io/ggml-org/llama.cpp@sha256:"
      + "80c40433402824a3e42e2f379ba5b2f87c435429734af9473497d4c233da4fdc";
    # Localhost only. The server sends CORS * and has no API key, so any
    # page in a local browser can call it; it reads no files beyond the
    # presets, so the worst case is borrowed GPU time.
    ports = [ "127.0.0.1:8080:8080" ];
    volumes = [
      "ollama:/root/.ollama:ro"
      "/home/d/models:/models:ro"
      "${presets}:/cfg/presets.ini:ro"
    ];
    extraOptions = [ "--device=nvidia.com/gpu=all" ];
    cmd = [
      "--server"
      "--host" "0.0.0.0"
      "--port" "8080"
      "--models-preset" "/cfg/presets.ini"
      "--models-max" "1"
    ];
  };
}
