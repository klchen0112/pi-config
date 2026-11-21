{
  description = "klchen 的 pi coding-agent 配置（基于 lukasl-dev/pi.nix）";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    pi = {
      url = "github:lukasl-dev/pi.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      pi,
      home-manager,
      ...
    }:
    let
      inherit (nixpkgs) lib;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      user = "klchen";
      homeDirectoryFor = system: if lib.hasSuffix "darwin" system then "/Users/${user}" else "/home/${user}";

      # 全局数据（纯值，不打 mkDefault，供 mkPi 显式合并）
      baseSettings = import ./config/settings.nix;
      baseModels = ./config/models.json;
      baseRules = ./config/AGENTS.md;

      # ---------- 每个项目用的 pi wrapper ----------
      mkPi =
        {
          pkgs,
          # 覆盖/追加全局 settings（与全局基底递归合并，同名键以这里为准）
          settings ? { },
          # 换掉全局 models.json
          models ? null,
          # 追加一段项目级指令（--append-system-prompt，叠加在全局 AGENTS.md 之后）
          rules ? null,
          skills ? [ ],
          extensions ? [ ],
          themes ? [ ],
          promptTemplates ? [ ],
          extraArgs ? [ ],
          environment ? null,
          # false = 只用项目配置，完全不要全局基底
          includeBase ? true,
          # 逃生舱：任意 pi.nix 模块（定义 pi.coding-agent.*）
          modules ? [ ],
        }:
        let
          # settings 递归合并：项目里只写要改的键，其余继承全局
          mergedSettings =
            if includeBase then lib.recursiveUpdate baseSettings settings else settings;

          # 全局指令在前、项目指令在后，两条 --append-system-prompt 同时生效
          ruleArgs =
            lib.optionals includeBase [
              "--append-system-prompt"
              (toString baseRules)
            ]
            ++ lib.optionals (rules != null) [
              "--append-system-prompt"
              (toString rules)
            ];

          module = {
            pi.coding-agent = {
              settings = mergedSettings;
              models = if models != null then models else (if includeBase then baseModels else null);
              skills = skills;
              extensions = extensions;
              themes = themes;
              promptTemplates = promptTemplates;
              environment = environment;
              extraArgs = ruleArgs ++ extraArgs;
            };
          };
        in
        (pi.lib.mkCodingAgent {
          inherit pkgs;
          modules = [ module ] ++ modules;
        }).coding-agent;

      # ---------- 直接可用的 devShell ----------
      mkShell =
        {
          pkgs,
          pi ? { },
          packages ? [ ],
          shellHook ? "",
          # true = 项目独立 agent 目录（$PWD/.pi/agent），不再写 ~/.pi/agent
          isolated ? false,
          name ? "devshell",
        }:
        pkgs.mkShell {
          inherit name;

          packages = [
            (mkPi (
              { inherit pkgs; }
              // builtins.removeAttrs pi [ "isolated" ]
            ))
          ] ++ packages;

          shellHook = ''
            ${lib.optionalString isolated ''
              export PI_CODING_AGENT_DIR="$PWD/.pi/agent"
              mkdir -p "$PI_CODING_AGENT_DIR"
              if [ ! -e "$PI_CODING_AGENT_DIR/auth.json" ] && [ -f "$HOME/.pi/agent/auth.json" ]; then
                ln -s "$HOME/.pi/agent/auth.json" "$PI_CODING_AGENT_DIR/auth.json"
              fi
            ''}
            ${shellHook}
          '';
        };

      # 独立（standalone）home-manager 配置，只包含 pi
      mkHome =
        system:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs { inherit system; };
          modules = [
            self.homeModules.default
            {
              home.username = user;
              home.homeDirectory = homeDirectoryFor system;
              home.stateVersion = "25.11";
            }
          ];
        };
    in
    {
      # 给 ~/dotfiles 用的模块入口
      homeModules = {
        default.imports = [
          pi.homeModules.default
          ./modules/pi.nix
        ];
        pi = self.homeModules.default;
      };

      # 给项目 flake 用的函数入口：
      #   pi-config.lib.mkPi      -> 一个 pi wrapper 包
      #   pi-config.lib.mkShell   -> 现成的 devShell
      lib = {
        inherit mkPi mkShell;
      };

      homeConfigurations = lib.genAttrs systems mkHome;

      packages = lib.genAttrs systems (system: {
        default = (mkHome system).activationPackage;

        # 直接用全局配置跑 pi，不装进 home-manager
        pi = mkPi { pkgs = import nixpkgs { inherit system; }; };
      });

      templates.default = {
        path = ./templates/project;
        description = "带项目级 pi 配置的 devshell 骨架";
      };

      checks = lib.genAttrs systems (system: {
        home = (mkHome system).activationPackage;
      });
    };
}
