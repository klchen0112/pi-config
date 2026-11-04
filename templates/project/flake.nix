{
  description = "PROJECT";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # 本地开发用 path:；推到 git 后换成 github:klchen/pi-config
    pi-config.url = "path:/home/klchen/pi-config";
  };

  outputs =
    {
      self,
      nixpkgs,
      pi-config,
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
    in
    {
      # 注意：动态属性不能再写成 `devShells.${system}.a` / `.b` 两次，
      # 那样会报 "dynamic attribute already defined"。
      devShells.${system} = {
        default = pi-config.lib.mkShell {
          inherit pkgs;
          name = "PROJECT";

          # 项目里额外要的命令行工具
          packages = [
            pkgs.jq
          ];

          # 项目级 pi 配置：全局 settings / 端点 / AGENTS.md 照旧生效，这里只加差异
          pi = {
            # 追加到全局 AGENTS.md 之后（两份 --append-system-prompt 都生效）
            rules = ./AGENTS.md;

            # 项目专属 skills / extensions（不写就继承全局）
            # skills = [ ./skills ];
            # extensions = [ ./extensions ];
            # models = ./models.json;

            # 只覆盖要改的 settings 键，其余继承全局（递归合并）
            # settings = { theme = "dark/dark"; };

            # 换默认模型
            # extraArgs = [ "--provider" "deepseek" "--model" "deepseek-flash" ];
          };

          # true = 用 $PWD/.pi/agent 当 agent 目录，不碰 ~/.pi/agent
          # isolated = true;

          shellHook = ''
            echo "pi: $(command -v pi)"
          '';
        };
      };
    };
}
