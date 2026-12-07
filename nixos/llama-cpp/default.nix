{
  config,
  lib,
  pkgs,
  ...
}:

# ~/.pi/agent/models.json
# {
#   "providers": {
#     "llama": {
#       "baseUrl": "http://127.0.0.1:8080/v1",
#       "api": "openai-completions",
#       "apiKey": "llama",
#       "models": [
#         {
#           "id": "qwen3.6",
#           "reasoning": true,
#           "input": ["text", "image"],
#           "contextWindow": 256000,
#           "maxTokens": 32000,
#           "compat": {
#             "supportsDeveloperRole": false,
#             "thinkingFormat": "qwen-chat-template"
#           }
#         }
#       ]
#     }
# }

let
  cfg = config.services.llama-cpp;

  # https://knightli.com/en/2026/05/26/rtx-3060-llama-cpp-n-cpu-moe-local-35b/
  modelsPreset = pkgs.writeText "models-preset.ini" (
    lib.generators.toINI { } {
      "*" = {
        sleep-idle-seconds = "600";
      };
      # https://unsloth.ai/docs/models/qwen4
      "qwen4" = {
        # download
        hf-repo = "unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL"; # 36.2G (24.7G weights + 11.5G engram)
        spec-type = "draft-mtp";
        spec-draft-n-max = "2";
        # sampling (official thinking mode defaults)
        temperature = "1.0";
        top-p = "0.95";
        top-k = "20";
        min-p = "0.00";
        # engine (engram >4G auto lazy-loads on CPU via mmap in v1.1.1)
        cpu-moe = true; # routed experts (21.6G) in RAM
        # tuned via scripts/moe-cache-tune.py (max 4559 MiB, leave ~460 MiB headroom for desktop/mmproj)
        moe-cache-mib = "4096";
        moe-cache-cpu-share = "0.8";
        # memory
        ctx-size = "131072"; # 128K
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";
      };
      # https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-UD-GGUF
      "qwen4-sc117" = {
        # download
        hf-repo = "SC117/Qwen4-35B-A3B-abliterated-UD-GGUF:UD-Q4_K_XL"; # 36.2G (same layout as unsloth)
        spec-type = "draft-mtp";
        spec-draft-n-max = "2";
        # sampling
        temperature = "1.0";
        top-p = "0.95";
        top-k = "20";
        min-p = "0.00";
        # engine
        cpu-moe = true;
        moe-cache-mib = "4096";
        moe-cache-cpu-share = "0.8";
        # memory
        ctx-size = "131072";
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";
      };
    }
  );
in

{
  options.services.llama-cpp = {
    enhance = lib.mkEnableOption "and enhance llama server";
  };

  config = lib.mkIf cfg.enhance {
    services.llama-cpp = {
      enable = true;
      package = pkgs.llama-cpp.override { cudaSupport = true; };
      # https://github.com/NixOS/nixpkgs/blob/master/pkgs/by-name/ll/llama-cpp/package.nix
      # package = (pkgs.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
      #   version = "9925";
      #   src = old.src.override {
      #     hash = "sha256-yX8BrHA0fIgIozBGOXnN72KlfqIcR/mnO5ttUBLvxZE=";
      #   };
      #   npmDepsHash = "sha256-6s9skw1wzEfm9QKktTqea3J+oudQAsS6O2VnZEMXAdw=";
      # });
      settings = {
        # `models-max` does not work in modelsPreset."*"
        models-max = "1";
        # Server slots (n_parallel), per-model `parallel` overrides this.
        # Set here to suppress the misleading "n_parallel is set to auto/4"
        # at init, model-level values log later as `load: --parallel`.
        # Single user, save ~700MB VRAM (no extra KV cache slots)
        parallel = "1";
        models-preset = modelsPreset;
      };
    };

    # SIGKILL after 10s instead of default 90s when process hangs
    systemd.services.llama-cpp.serviceConfig.TimeoutStopSec = 10;
  };
}
