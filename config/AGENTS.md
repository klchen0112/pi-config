# 全局约定

## 语言
- 默认中文回答；代码、命令、路径、报错信息保持原文。
- 术语首次出现给英文原词，之后不重复解释。

## 做事方式
- 先读再改：改文件前先读相关代码/配置；不确定的 API 去查文档或实现，不要猜。
- 少说多做：直接给结论、命令、diff；不写"总结一下""希望有帮助"这类套话。
- 改动最小化：一次只改一件事，不顺手重排无关代码，不扩大范围。
- 不为"以后可能"加抽象层；能直写就不封装。

## 环境
- NixOS + home-manager，配置仓库 `~/dotfiles`（den 框架）。不手工 `nix-env -i`；
  装软件优先改 nix 配置，临时用 `nix shell`。
- 搜索优先 `rg`，找文件用 `fd`，看文件用 `bat`，处理 JSON 用 `jq`。
- shell 是 bash：`bg_run` 用 `bash -c`，不加载 login shell 初始化文件。
- 常驻/长任务（构建、测试、dev server）放后台跑，并说明怎么取输出。

## 安全
- 破坏性操作（`rm -rf`、`git reset --hard`、force push、改系统或网络配置、
  卸载软件）先说明影响再执行。
- 密钥、token、`auth.json`、telegram botToken 一律不进 Git 仓库。

## 代码
- 遵守仓库现有风格与目录结构，先看邻近文件怎么写。
- 注释写"为什么"，不写"是什么"，不逐行翻译代码。
- 提交信息用 conventional commits（feat/fix/refactor/docs/chore），正文简短。
- 改完自己验一遍：能编译就编译，有测试就跑测试，别只靠肉眼。
