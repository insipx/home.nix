{ config, pkgs, ... }:
let
  username = config.my.username;
  home = config.users.users.${username}.home;
  stateDir = "${home}/Library/Application Support/qwen3-tts";
in
{
  # MLX-Audio serves Qwen3-TTS through POST /v1/audio/speech; interactive docs
  # are at http://cyllene.jupiter.lan:8000/docs. Models download on first use.
  # Python wheels are locked separately because nixpkgs has no mlx-audio package.
  launchd.daemons.qwen3-tts = {
    environment = {
      HOME = home;
      UV_PROJECT_ENVIRONMENT = "${stateDir}/venv";
      UV_CACHE_DIR = "${home}/Library/Caches/qwen3-tts/uv";
      HF_HOME = "${home}/Library/Caches/qwen3-tts/huggingface";
      SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      PYTHONUNBUFFERED = "1";
    };
    path = [ pkgs.ffmpeg ];
    script = ''
      set -eu
      /bin/mkdir -p "${stateDir}"
      # First start needs network access; subsequent starts reuse the environment.
      ${pkgs.uv}/bin/uv sync --project ${./qwen3-tts} \
        --frozen --no-dev --no-python-downloads --python ${pkgs.python313}/bin/python3
      exec "${stateDir}/venv/bin/mlx_audio.server" \
        --host 0.0.0.0 --port 8000 --log-dir "${home}/Library/Logs"
    '';
    serviceConfig = {
      UserName = username;
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
      StandardOutPath = "${home}/Library/Logs/qwen3-tts.log";
      StandardErrorPath = "${home}/Library/Logs/qwen3-tts.log";
    };
  };
}
