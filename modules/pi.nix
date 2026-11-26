{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.pi;

  # 全局基底（settings/models/rules），项目侧可用普通定义覆盖
  base = import ../lib/base.nix { inherit lib; };
in
{
  options.my.pi = {
    # 这个模块存在的意义就是配 pi，默认开
    enable = lib.mkEnableOption "klchen 的 pi 配置" // {
      default = true;
    };

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      description = ''
        pi 可执行文件覆盖。null 表示使用 pi.nix 自带的 coding-agent
        （跟随上游 VERSION.json，目前 v1.5.0）。

        想跟 nixpkgs / numtide/llm-agents.nix 的版本走时可以设成
        `pkgs.llm-agents.pi`（需要先加 llm-agents overlay）。
      '';
      example = lib.literalExpression "pkgs.llm-agents.pi";
    };

    jail = lib.mkEnableOption "bubblewrap 沙箱（pi.nix 的 jail.nix 集成）";

    mcp = {
      enable = lib.mkEnableOption "pi-mcp-adapter 的服务表（~/.config/mcp/mcp.json）" // {
        default = true;
      };

      servers = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
        default = {
          # 服务由 ~/dotfiles 的 org-wiki-mcp 代理常驻暴露（Emacs + mcp-proxy），
          # 客户端只连地址，不再各自 spawn stdio 桥。
          org_wiki_memory = {
            url = "http://127.0.0.1:8808/mcp";
            directTools = true;
          };
        };
        description = ''
          原样写进 `~/.config/mcp/mcp.json` 的 `mcpServers`。内置 MCP 网关在
          settings 里被 `-builtin:mcp` 关掉了，实际读取方是 pi-mcp-adapter。
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.pi.coding-agent = base // {
      enable = true;

      # 写入 ~/.pi/agent/settings.json（启动时 jq 合并，这里的键优先）
      environment.PI_CODING_AGENT_DIR.value = "${config.home.homeDirectory}/.pi/agent";

      package = lib.mkIf (cfg.package != null) cfg.package;
      jail.enable = cfg.jail;
    };

    # pi-web-access 的 web-search.json 不在 pi.nix 的选项里。
    # 它会由 curator 在运行时改写，所以用 jq 合并（nix 里的键优先），
    # 而不是 home.file 软链到 store。
    home.activation.piWebSearchConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      export PATH="${lib.makeBinPath [
        pkgs.coreutils
        pkgs.jq
      ]}:$PATH"

      agentDir="${config.home.homeDirectory}/.pi/agent"
      configFile="$agentDir/web-search.json"
      mkdir -p "$agentDir"

      if [ -L "$configFile" ]; then
        rm -f "$configFile"
      fi

      tmp="$(mktemp "$agentDir/web-search.json.XXXXXX")"
      if [ -f "$configFile" ]; then
        jq -s '.[0] * .[1]' "$configFile" ${../config/web-search.json} > "$tmp"
      else
        printf '%s\n' '{}' | jq -s '.[0] * .[1]' - ${../config/web-search.json} > "$tmp"
      fi
      chmod 0600 "$tmp"

      if [ ! -f "$configFile" ] || ! cmp -s "$tmp" "$configFile"; then
        mv "$tmp" "$configFile"
      else
        rm -f "$tmp"
      fi
    '';

    xdg.configFile."mcp/mcp.json" = lib.mkIf cfg.mcp.enable {
      text = builtins.toJSON { mcpServers = cfg.mcp.servers; };
    };
  };
}
