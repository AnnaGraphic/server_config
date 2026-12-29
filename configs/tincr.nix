{ config, ... }: let
  # tincr mesh between spezi and udo.
  # tincd is built from source via the tincr flake (pinned below).
  # The module needs systemd-networkd for the TUN device; it sets
  # networking.useNetworkd = true (mkDefault). NetworkManager keeps
  # managing the other interfaces, networkd only the tinc-mesh one.
  quirks.spezi.ipv4addr = "10.21.0.1";
  quirks.udo.ipv4addr = "10.21.0.2";

  cfg = quirks.${config.networking.hostName};
  peer = {
    spezi = "udo";
    udo = "spezi";
  }.${config.networking.hostName};
in {
  imports = [
    (builtins.getFlake "github:tincr/tincr/ed705ea85e9c2136ab372af0754dac9d6c4aff1f").nixosModules.tincr
  ];

  services.tincr.networks.mesh = {
    nodeName = config.networking.hostName;
    # The module does not generate keys. On the machine holding
    # ~/Sync/secrets, run once per host:
    #   install -d -m 0700 ~/Sync/secrets/<host>/tincr
    #   nix shell github:tincr/tincr#tincd -c \
    #     'tinc -c ~/Sync/secrets/<host>/tincr generate-ed25519-keys'
    # deploy.sh rsyncs the key to /etc/panda/secrets/tincr/.
    # Put the printed public key into hosts below.
    ed25519PrivateKeyFile = "/etc/panda/secrets/tincr/ed25519_key.priv";
    addresses = [ "${cfg.ipv4addr}/24" ];
    connectTo = [ peer ];
    openFirewall = true;
    hosts = {
      spezi = ''
        Subnet = 10.21.0.1/32
      '';
      udo = ''
        Subnet = 10.21.0.2/32
      '';
    };
  };

  # provides the `tinc` admin command (invite, dump nodes, ...)
  environment.systemPackages = [ config.services.tincr.package ];
}
