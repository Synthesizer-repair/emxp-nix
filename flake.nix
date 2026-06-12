{
  description = "EMXP (E-mu vintage sampler tool) under Wine — classic WoW64, win32 prefix, real VK_ESCAPE";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-25.05";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = pkgs.lib;

      wine = pkgs.wineWowPackages.stable; # classic WoW64
      wineArch = "win32";

      runtimeBins = [
        wine
        pkgs.winetricks
        pkgs.bash
        pkgs.coreutils
        pkgs.gnused
        pkgs.gnugrep
        pkgs.util-linux # lsblk
        pkgs.ddrescue
      ];

      mkScript =
        name: src: extraWrap:
        pkgs.runCommandLocal name
          {
            nativeBuildInputs = [ pkgs.makeWrapper ];
            meta = {
              description = "EMXP under Wine: ${name}";
              homepage = "http://www.emxp.net";
              platforms = [ system ];
              mainProgram = name;
            };
          }
          ''
            install -Dm755 ${src} $out/bin/${name}
            wrapProgram $out/bin/${name} \
              --prefix PATH : ${lib.makeBinPath runtimeBins} ${extraWrap}
          '';

      emxp = mkScript "emxp" ./scripts/emxp.sh "--set-default EMXP_WINEARCH ${wineArch}";
      emxp-image = mkScript "emxp-image" ./scripts/emxp-image.sh "";
      emxp-map = mkScript "emxp-map" ./scripts/emxp-map.sh "";

      desktopItem = pkgs.makeDesktopItem {
        name = "emxp";
        desktopName = "EMXP (E-mu sampler tool)";
        genericName = "E-mu vintage sampler utility";
        comment = "Read/write/convert E-mu sampler banks and disks (Wine)";
        exec = "emxp";
        terminal = false;
        categories = [
          "AudioVideo"
          "Audio"
          "Utility"
        ];
      };

      emxp-suite = pkgs.symlinkJoin {
        name = "emxp-suite";
        paths = [
          emxp
          emxp-image
          emxp-map
          desktopItem
        ];
        meta = {
          description = "EMXP under Wine: launcher + media imaging + device mapping";
          homepage = "http://www.emxp.net";
          platforms = [ system ];
          mainProgram = "emxp";
        };
      };
    in
    {
      packages.${system} = {
        inherit emxp emxp-image emxp-map;
        default = emxp-suite;
      };

      apps.${system} = {
        default = {
          type = "app";
          program = "${emxp}/bin/emxp";
        };
        emxp = {
          type = "app";
          program = "${emxp}/bin/emxp";
        };
        emxp-image = {
          type = "app";
          program = "${emxp-image}/bin/emxp-image";
        };
        emxp-map = {
          type = "app";
          program = "${emxp-map}/bin/emxp-map";
        };
      };

      # `pkgs.emxp-suite` for overlay users.
      overlays.default = _final: _prev: { inherit emxp-suite; };

      # home-manager: imports = [ emxp-nix.homeModules.default ];
      homeModules.default = _: { home.packages = [ emxp-suite ]; };

      # NixOS, system-wide: imports = [ emxp-nix.nixosModules.default ];
      # For raw media access (emxp-image / emxp-map without sudo), additionally
      # add your user to the "disk" group:
      #   users.users.<you>.extraGroups = [ "disk" ];
      nixosModules.default = _: {
        environment.systemPackages = [ emxp-suite ];
      };
    };
}
