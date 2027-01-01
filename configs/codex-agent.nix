{
  boot.enableContainers = true;
  virtualisation.containers.enable = true;

  networking.nat = {
    enable = true;
    enableIPv6 = true;
  };

  networking.firewall.extraCommands = ''
    iptables -t nat -A POSTROUTING \
      -s 192.168.102.0/24 ! -d 192.168.102.0/24 \
      -j MASQUERADE
  '';

  networking.firewall.extraStopCommands = ''
    iptables -t nat -D POSTROUTING \
      -s 192.168.102.0/24 ! -d 192.168.102.0/24 \
      -j MASQUERADE || true
  '';

  containers.codex-agent = {
    autoStart = true;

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

    hostAddress = "192.168.102.20";
    localAddress = "192.168.102.21";

    config = { config, pkgs, lib, ... }: {

      imports = [
        ../configs/packages.nix
      ];

      networking = {
        useHostResolvConf = lib.mkForce false;
      };

      services.resolved.enable = true;

      # create a dedicated unprivileged user
      users.users.codex = {
        isSystemUser = true;
        group = "codex";
        home = "/var/lib/codex-agent";
        createHome = true;
        shell = pkgs.bashInteractive;
      };
      users.groups.codex = {};

      environment.systemPackages = with pkgs; [
        coreutils
        git
        nodejs
        python3
        codex
      ];

      systemd.services.codex-agent = {
        description = "Codex App Server";
        wantedBy = [ "multi-user.target" ];

        # keep an open stdin source to run codex app-server as a persistent
        # JSON-RPC service over stdio
        serviceConfig = {
          ExecStart = "${pkgs.bash}/bin/bash -lc 'exec ${pkgs.codex}/bin/codex app-server --listen stdio:// < <(${pkgs.coreutils}/bin/tail -f /dev/null)'";
          Restart = "on-failure";
          RestartSec = "5s";
          User = "codex";
          Group = "codex";
          StateDirectory = "codex-agent";
          WorkingDirectory = "/var/lib/codex-agent";
          StandardOutput = "journal";
          StandardError = "journal";

          # security hardening
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          Environment = [
            "HOME=/var/lib/codex-agent"
            "CODEX_HOME=/var/lib/codex-agent/.codex"
            "OLLAMA_BASE_URL=http://ai.cbrp3.c-base.org/v1"
            "OPENAI_API_KEY=ollama"
          ];
        };

        environment = {
          HOME = "/var/lib/codex-agent";
          CODEX_HOME = "/var/lib/codex-agent/.codex";
        };
      };

      systemd.tmpfiles.rules = [
        "d /var/lib/codex-agent/.codex 0750 codex codex -"
      ];
      system.stateVersion = "26.05";
    };
  };
}
