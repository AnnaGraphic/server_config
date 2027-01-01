{
  boot.enableContainers = true;
  virtualisation.containers.enable = true;

  networking.nat = {
    enable = true;
    internalInterfaces = [ "ve-pi-agent" ];
  };

  networking.extraHosts = "10.0.1.148 ai.cbrp3.c-base.org";

  networking.firewall.extraCommands = ''
    iptables -t nat -A POSTROUTING \
      -s 192.168.100.0/24 ! -d 192.168.100.0/24 \
      -j MASQUERADE
  '';

  networking.firewall.extraStopCommands = ''
    iptables -t nat -D POSTROUTING \
      -s 192.168.100.0/24 ! -d 192.168.100.0/24 \
      -j MASQUERADE || true
  '';

  containers.pi-agent = {
    autoStart = true;

    # TODO: ensure portable path
    bindMounts."/work" = {
      hostPath = "/home/panda/Sync/code/pi";
      isReadOnly = false;
    };

    bindMounts."/server-config" = {
      hostPath = "/home/panda/Sync/code/server";
      isReadOnly = true;
    };

    bindMounts."/opt/agent-skills" = {
      hostPath = "/home/panda/Sync/code/agent-skills";
      isReadOnly = true;
    };

    privateNetwork = true;

    hostAddress = "192.168.100.20";
    localAddress = "192.168.100.21";

    config = { config, pkgs, lib, ... }: {

      imports = [
        ../configs/packages.nix
      ];

      environment.etc."pi-agent/models.json".text =
        builtins.toJSON {
          providers.cbase = {
            baseUrl = "https://ai.cbrp3.c-base.org/ollama/v1";
            api = "openai-completions";
            # non-empty string required
            apiKey = "ollama";

            models = [
              {
                id = "Qwen4-35B-A3B";
                name = "c-base Qwen4 35B A3B";
                reasoning = true;
                input = [ "text" ];
              }
              {
                id = "Muse-Glimmer-1.5-30B";
                name = "c-base Muse Glimmer 1.5 30B";
                reasoning = true;
                input = [ "text" ];
              }
              {
                id = "Gemma-4-E4B-it-MTP-GGUF";
                name = "c-base Gemma 4 E4B";
                contextWindow = 131072;
                input = [ "text" "image" ];
              }
              {
                id = "Leanstral-1.5-119B-A6B-GGUF";
                name = "c-base Leanstral 1.5 119B";
                reasoning = true;
                contextWindow = 1048576;
                input = [ "text" "image" ];
              }
            ];
          };
        };

      networking = {
        useHostResolvConf = lib.mkForce false;
        nameservers = [
          "10.0.1.254"
          "1.1.1.1"
        ];
      };

      services.resolved.enable = true;

      # create a dedicated unprivileged user
      users.users.pi = {
        isSystemUser = true;
        group = "pi";
        home = "/var/lib/pi-agent";
        createHome = true;
        shell = pkgs.bashInteractive;
      };
      users.groups.pi = {};

      # example runtime (adjust depending on Pi requirements)
      environment.systemPackages = with pkgs; [
        coreutils
        git
        nodejs
        python3
        pi
      ];

      systemd.services.pi-agent = {
        description = "Pi Coding Agent";
        wantedBy = [ "multi-user.target" ];

        serviceConfig = {
          # keep an open stdin source to run pi as a persistent RPC service
          ExecStart = pkgs.writers.writeDash "pi-agent" ''
            exec ${pkgs.pi}/bin/pi --mode rpc --verbose < <(${pkgs.coreutils}/bin/tail -f /dev/null)
          '';
          Restart = "on-failure";
          RestartIfChanged = true;
          RestartSec = "5s";
          User = "pi";
          StateDirectory = "pi-agent";
          WorkingDirectory = "/var/lib/pi-agent";
          StandardOutput = "journal";
          StandardError = "journal";

          # security hardening
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
        };

        environment = {
          HOME = "/var/lib/pi-agent";
          PI_CODING_AGENT_DIR = "/var/lib/pi-agent/.pi/agent";
        };
      };

      systemd.tmpfiles.rules = [
        "d /var/lib/pi-agent/.pi/agent 0750 pi pi -"
        "L+ /var/lib/pi-agent/.pi/agent/models.json - - - - /etc/pi-agent/models.json"
      ];
      system.stateVersion = "25.11";
    };
  };
}
