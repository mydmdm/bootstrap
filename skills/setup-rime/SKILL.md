---
name: setup-rime
description: 在 Windows 10/11 上复现本仓库的小狼毫（Weasel）+ 雾凇拼音（rime-ice）开发者中英混输环境。用于新机安装、添加或同步自定义英文技术词、同步定制配置或排查重新部署。
---

# 配置小狼毫 + 雾凇拼音

在 Windows 上使用实际打字的 Windows 帐户运行，不要切换到另一个管理员帐户执行。需要网络下载雾凇拼音；缺少小狼毫时还需要 WinGet，或先从[官方发布页](https://github.com/rime/weasel/releases/tag/0.18.0)安装小狼毫。

## 一键安装

从仓库根目录执行：

```powershell
& .\skills\setup-rime\setup.ps1
```

Agent 应执行脚本而不是手工重写配置。从其他目录启动时，使用该 skill 同目录下 `setup.ps1` 的绝对路径。如果用户只要求预演，可把文件写到一个独立的测试目录，且不安装或重新部署：

```powershell
& .\skills\setup-rime\setup.ps1 -SkipDeploy -RimeUserDir (Join-Path $env:TEMP 'rime-setup-preview')
```

脚本定位已安装的小狼毫（基线为 `0.18.0.0`；不替换已有版本），并从注册表解析实际用户目录，未设置时使用 `%APPDATA%\Rime`。它下载固定修订的雾凇拼音（`1b6b7d8f02889df9a7fb17e6597bcb4b3835c8f9`），安装词库、OpenCC 数据和上游 Lua，再应用 `config` 下的定制并执行 `WeaselDeployer.exe /deploy`。升级雾凇拼音时，需重新检查 `default.custom.yaml` 中禁用 `-` 和 `=` 翻页的绑定索引。

已存在且即将被覆盖的文件会先备份到目标用户目录下的 `bootstrap-backup-*`；同内容不重复写入。已有 `custom_phrase.txt`、用户词库、设备标识及同步设置不会被覆盖，也不会删除整个 `build`。本仓库不携带个人短语或历史候选权重。如需迁移这些数据，请通过小狼毫的“同步用户资料”私下迁移学习词库，并单独复制自己的 `custom_phrase.txt`，不要提交到 Git。

## 添加和同步英文技术词

1. 编辑 [config/custom_words.txt](./config/custom_words.txt)。每行写“上屏文本、全小写编码”，用一个真实的 **Tab** 分隔，保存为 UTF-8。不需要权重。例如：

   ```text
   materialize	materialize
   langgraph	langgraph
   ```

2. 在仓库根目录重新运行 `.\skills\setup-rime\setup.ps1`。脚本从干净的上游副本生成 `en_dicts/en_ext.dict.yaml`，把自定义词追加到末尾，再同步并重新部署。不会因重复运行而重复追加，也不会替换原生 `melt_eng` 词典或拼写规则。其他机器拉取更新后运行同一命令。若目标机曾手工加词，先把需要保留的词写进仓库；被覆盖的目标机词表会备份。
3. 从上一版升级时，脚本会备份并移走上一版生成的 `melt_eng.custom.yaml`。如果该补丁还包含你自己的设置，请手动去掉其中指向 `en_custom` 的词典覆盖，再运行脚本。

临时新词也可尝试连续输入，并选中英文翻译器拼出的完整候选进行学习。中英文候选使用雾凇默认排序，不再强制英文全词置顶。需要稳定复现的词请写入上述词表。

中文使用全拼，关闭简拼和未完成音节的补全，保留拼写纠错。升级雾凇时，需确认 [rime_ice.custom.yaml](./config/rime_ice.custom.yaml) 中 `speller/algebra` 的 `@4`、`@5` 仍对应两条 `abbrev` 规则。

## 验收

1. 在记事本中用 `Win + Space` 切到小狼毫，按 `F4` 打开方案菜单并确认“雾凇拼音”。
2. 在中文模式输入 `ni`：候选应竖排，一页最多 6 个，`↑` / `↓` 或 `,` / `.` 可向上 / 向下翻页，`-`、`=`、`+` 不用于翻页；不应在应用光标处显示行内预编辑。
3. 输入 `nihao`、`chengshi` 应能选到“你好”“城市”；输入 `nh`、`chsh`、`nih` 不应再通过简拼或音节补全得到对应词语。
4. 在中文模式输入 `shi`，检查中文候选正常；输入 `branch`、`materialize` 和 `langgraph`，检查完整英文词仍可选，不要求排第一。输入 `rime-ice` 时 `-` 应留在编码中，不应触发翻页。若英文词缺失，检查 `build` 下是否已生成 `melt_eng.table.bin` 和 `melt_eng.prism.bin`，再检查追加词条的 Tab 分隔符。
5. 检查中文模式下的常用技术符号，如 `/`、`|`、`{`。切换至 VS Code 或 Windows Terminal，确认默认进入英文模式。用 `Shift + Delete` 可删除对应的已学习候选，不会修改仓库词表。

## 排查

- 部署后没有候选：先在记事本测试，不要用默认英文的 IDE 或终端；确认任务栏中已启用小狼毫。若新装后未出现，可先注销并重新登录。
- 词库缺失、Lua 加载失败或部署不完整：检查 `%TEMP%\rime.weasel` 下最新的 `*.ERROR.log`，并确认实际用户目录的 `build` 里已生成雾凇方案和词表。不要直接删除用户目录；如需回滚，将备份中对应文件复制回原位置，再重新部署。
