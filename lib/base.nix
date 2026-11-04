# 本仓库的共享基底：全局 settings / 自定义端点 / 全局指令。
# 全部用 mkDefault，所以项目侧可以用普通优先级覆盖任意键。
{ lib, ... }:
{
  settings = lib.mkDefault (import ../config/settings.nix);
  models = lib.mkDefault ../config/models.json;
  rules = lib.mkDefault ../config/AGENTS.md;
}
