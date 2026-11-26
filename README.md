# pi-config

我自己的 [pi](https://github.com/earendil-works/pi) 配置。

底座是 [lukasl-dev/pi.nix](https://github.com/lukasl-dev/pi.nix) 的 home-manager 模块
（`programs.pi.coding-agent`），这里只放"我自己的那层"：settings、模型端点、全局指令，
以及给每个项目 devshell 用的 per-project 配置入口。之前手写在
`~/.pi/agent/{settings.json,models.json}` 的内容全部搬进来了。

## 结构

```
flake.nix                  # homeModules / lib.mkPi / lib.mkShell / templates
modules/pi.nix             # 我的 pi 模块（my.pi.* 选项、coding-agent 赋值、MCP 服务表）
lib/base.nix               # Home Manager 侧的基底（mkDefault，可被项目覆盖）
config/settings.nix        # settings.json 的内容（模型、主题、pi 包列表…）
config/models.json         # 自定义 OpenAI 兼容端点（hermes / a99r50）
config/web-search.json     # pi-web-access 配置（DeepSeek Search，key 从 auth.json 读）
config/AGENTS.md           # 用户级全局指令
templates/project/         # `nix flake init -t` 用的项目骨架
```

## 1. 全局（HOME）配置

```bash
# 构建（验证能求值/能装）
nix build .#default

# 只装 pi 并写入 ~/.pi/agent
nix run home-manager/master -- switch -b backup --flake .#x86_64-linux
```

接进 `~/dotfiles`：

```nix
# modules/llm/pi.nix 里
flake-file.inputs.pi-config = {
  url = "github:klchen0112/pi-config";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};

den.aspects.pi = {
  pi = { pkgs, ... }: {
    imports = [ inputs.pi-config.homeModules.default ];
    my.pi.package = pkgs.llm-agents.pi;
  };
};
```

| 选项 | 默认 | 说明 |
| --- | --- | --- |
| `my.pi.enable` | `true` | 开关 |
| `my.pi.package` | `null` | `null` = pi.nix 自带的 `coding-agent`（目前 v1.5.0）；`pkgs.llm-agents.pi` = 跟 nixpkgs |
| `my.pi.jail` | `false` | bubblewrap 沙箱（jail.nix），要额外路径就改 `programs.pi.coding-agent.jail.permissions` |
| `my.pi.mcp.enable` | `true` | 是否生成 `~/.config/mcp/mcp.json` |
| `my.pi.mcp.servers` | org-wiki 记忆服务 | 原样写进 `mcpServers` 的服务表 |

## 2. 每个项目的 devshell

项目 flake 里直接调 `pi-config.lib.mkShell`，得到带项目配置的 `pi`：

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    pi-config.url = "path:/home/klchen/pi-config";
  };

  outputs = { self, nixpkgs, pi-config }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
    in {
      devShells.${system}.default = pi-config.lib.mkShell {
        inherit pkgs;
        packages = [ pkgs.jq ];          # devShell 里额外的工具
        pi = {
          rules = ./AGENTS.md;           # 追加在全局 AGENTS.md 之后
          skills = [ ./skills ];         # 项目 skills
          settings.quietStartup = true;  # 只覆盖要改的键，其余继承全局
        };
      };
    };
}
```

`nix develop` 之后 `pi` 就是配好项目上下文的那份：

- `settings` 与全局 `config/settings.nix` **递归合并**，只覆盖写的键；
- `rules` 用第二条 `--append-system-prompt` 追加，全局指令不会被顶掉；
- `models` 不写就沿用全局 `models.json`（同一批端点/密钥）；
- agent 目录默认还是 `~/.pi/agent`，所以 `auth.json`、sessions、包安装都不重复。

### lib API

| 入口 | 说明 |
| --- | --- |
| `lib.mkShell { pkgs, pi ? {}, packages ? [], shellHook ? "", isolated ? false, name ? }` | 现成的 `pkgs.mkShell`，`pi` 已在 PATH 里 |
| `lib.mkPi { pkgs, settings ? {}, models ? null, rules ? null, skills ? [], extensions ? [], themes ? [], promptTemplates ? [], extraArgs ? [], environment ? null, includeBase ? true, modules ? [] }` | 只要 wrapper 包，自己塞进 devShell / `nix shell` / 镜像 |
| `includeBase = false` | 完全不要全局 settings / 端点 / AGENTS.md，纯项目配置 |
| `isolated = true`（仅 mkShell） | agent 目录切到 `$PWD/.pi/agent`，自动软链 `auth.json`；适合"项目要独立模型/独立装包"的场景 |
| `modules = [ ... ]` | 逃生舱：直接写 pi.nix 的 `pi.coding-agent.*` 模块 |

新增项目：`nix flake init -t /home/klchen/pi-config` 拿到 `templates/project`（含 `AGENTS.md` 骨架）。

## 坑 / 注意事项

1. **settings.json 变成声明式的。** 模块用 jq 把 `config/settings.nix` 合并进现有
   `~/.pi/agent/settings.json`，nix 里出现的键优先。`/install` 新装的包会在下次启动被
   `packages` 列表覆盖 —— 要加包就加到 `config/settings.nix`。
   `lastChangelogVersion` 之类的运行状态键不在 nix 里，会被保留。
2. **models.json 只在缺失时安装**（pi.nix 模块行为，不覆盖已存在文件）。改了
   `config/models.json` 之后先 `rm ~/.pi/agent/models.json` 再启动 pi。
   `config/web-search.json` 由 `home.activation.piWebSearchConfig` 用 jq 合并进
   `~/.pi/agent/web-search.json`（nix 里的键优先，其余运行态键保留）。
3. **skills 不在这里管。** `~/.pi/agent/skills` 由 dotfiles 的 `modules/llm/skill.nix`
   （agent-skills-nix，`targets.pi.enable`）同步，重复声明会打架。
4. **不进仓库的东西：** `auth.json`、`telegram.json`（含 botToken）、`sessions/`。
5. **改动要先 push。** dotfiles 和项目 flake 都取
   `github:klchen0112/pi-config`，所以改完要 commit + push，再到消费方
   `nix flake update pi-config`。临时调本仓可用 `path:/home/klchen/pi-config`，
   但它不跟随本地改动。
6. **动态属性写法。** `devShells.${system}.a` 和 `.b` 不能各写一行（会报
   `dynamic attribute already defined`），要写成
   `devShells.${system} = { a = ...; b = ...; }`。
7. **版本：** 本项目默认使用 pi.nix 锁定的版本。dotfiles 通过
   `my.pi.package = pkgs.llm-agents.pi` 跟随自己的 llm-agents 输入（项目侧可用
   `lib.mkPi { modules = [ { pi.coding-agent.package = pkgs.llm-agents.pi; } ]; }`）。
8. `models.json` 里有内网主机名（`i12400.klchen.duckdns.org`），仓库要公开先清掉。
9. **MCP 服务表在这里。** `~/.config/mcp/mcp.json` 由 `my.pi.mcp.servers` 生成，
   默认只有 org-wiki 记忆服务，指向 `~/dotfiles` 常驻的代理
   （`127.0.0.1:8808`，Emacs 里的 mcp-server-lib 由 mcp-proxy 转 HTTP）。

## 已验证

- `nix eval .#homeConfigurations.x86_64-linux.config.xdg.configFile."mcp/mcp.json".text` →
  `org_wiki_memory` 指向 `http://127.0.0.1:8808/mcp`

- `nix eval .#homeConfigurations.x86_64-linux.config.programs.pi.coding-agent.settings` → 13 个包、`light/light` 主题和 `deepseek/deepseek-flash` 默认模型
- `nix build .#packages.x86_64-linux.pi` → pi 1.5.0 wrapper，启动参数里两条
  `--append-system-prompt`（全局 + 项目）与 `--skill` 正常
- 项目侧 `settings` 递归合并：项目只写 `theme`/`quietStartup`，其余键仍来自全局
