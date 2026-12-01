# pi 的 settings.json 内容。
# 写入 ~/.pi/agent/settings.json（启动时由 jq 合并，这里的键优先）。
# 参考：https://pi.dev/docs/settings
{
  "$schema" = "https://pi.dev/schemas/settings.schema.json";

  # ---------- 模型 ----------
  defaultProvider = "deepseek";
  defaultModel = "deepseek-flash";
  # DeepSeek 只支持 low/high/max 三档 thinking，默认直接拉满。
  modelThinkingLevels = {
    "deepseek/deepseek-flash" = "max";
    "deepseek/deepseek-v4-pro" = "max";
  };
  hideThinkingBlock = true;

  # ---------- 界面 ----------
  theme = "light/light";
  quietStartup = true;
  showHardwareCursor = true;
  terminal.showTerminalProgress = true;

  # ---------- 资源 ----------
  # pi 包管理器安装的扩展/工具。想加包就加在这里，别用 /install（会被覆盖）。
  packages = [
    "npm:pi-subagents"
    "npm:pi-web-access"
    "npm:pi-cache-graph"
    "npm:@earendil-works/pi-durable"
    "npm:@earendil-works/pi-ai"
    "npm:@earendil-works/chord"
    "npm:@llblab/pi-telegram"
    "npm:pi-powerline-footer"
    "npm:pi-background-tasks"
    "npm:pi-goal-x"
    "npm:pi-lens"
    "npm:pi-btw"
    "npm:pi-mcp-adapter"

    # ponytail：每轮往 system prompt 注入常驻规则，并提供 /ponytail 模式切换
    # 和 /ponytail-review|audit|debt|gain|help 命令。
    # skills = [ ]：六个 skill 已由 ~/dotfiles 的 agent-skills-nix 同步到
    # ~/.pi/agent/skills/ponytail/*，包里那份同名 skill 不重复加载。
    # rev 与 dotfiles 的 ponytail-skills flake input 保持一致，升级时两处一起改。
    {
      source = "git:github.com/DietrichGebert/ponytail@ebd8654c2c627f721eb8f9c0d1bd4090a29f9e10";
      skills = [ ];
    }
  ];

  # 关掉内置 MCP 网关，改用 pi-mcp-adapter 提供的 mcp 工具
  extensions = [ "-builtin:mcp" ];

  # `skills` 故意留空：~/.pi/agent/skills 由 ~/dotfiles 的
  # agent-skills-nix（modules/llm/skill.nix, targets.pi）声明式同步。

  # ---------- 可按需打开 ----------
  # showCacheMissNotices = true;        # 显示缓存命中/压缩提示
  # defaultTools = [ "+codemode" ];     # 启用 codemode 工具
  # compaction = { reserveTokens = 32768; keepRecentTokens = 40000; };
}
