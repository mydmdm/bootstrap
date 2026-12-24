---
name: setup-bare-metal-linux
description: 按需盘点和配置 Linux 裸机开发环境，包括 Git、Python/Conda、NVIDIA CUDA/PyTorch、GNU Screen，以及可选的 Vim 和 Emacs 配置。用于新机初始化、已有环境验证或迁移配置。
---

# Linux 裸机开发环境

Git、Python、NVIDIA GPU/CUDA、Screen 和可选编辑器配置是同一个 skill 的独立模块。只做用户要求的模块，不因发现工具缺失就自动安装。以下命令从本仓库根目录运行；在远程机器上，先确认当前终端确实连到了目标主机，并使用实际开发帐户。

## 先盘点，再执行

```bash
bash skills/setup-bare-metal-linux/setup.sh check
```

`check` 只报告系统、可用工具、NVIDIA 驱动查询和常见 CUDA 安装目录，不安装软件或改配置。命令成功退出不代表 GPU 可用。区分项目目录、用户家目录和系统级变更；如果需要提权、安装系统包、修改驱动或重启，先说明影响并取得确认。不要把本机、WSL 或容器的硬件探测当成目标裸机的结果。

在 Debian/Ubuntu 上，经确认后只安装缺少的包，例如 `git`、`python3`、`python3-venv`、`screen`。先执行 `sudo apt-get update`，再用 `sudo apt-get install` 安装明确列出的包。其他发行版使用自己的包管理器。

## Git：仅配置目标仓库

不猜作者姓名或邮箱，不把占位值写入配置。需要配置时，使用用户提供的身份和仓库根目录：

```bash
bash skills/setup-bare-metal-linux/setup.sh git "$repo" "$git_name" "$git_email"
git -C "$repo" config --local --get user.name
git -C "$repo" config --local --get user.email
```

## Python：使用项目的环境

优先复用项目已经指定的 Python 环境和依赖文件。如果项目没有约定、用户需要新环境，且 `.venv` 不存在，在目标项目根目录执行：

```bash
python3 -m venv .venv
.venv/bin/python --version
.venv/bin/python -m pip --version
```

如果创建失败并提示缺少 `ensurepip`，先检查是否缺少与目标 Python 版本匹配的发行版 venv 软件包，不用系统 pip 绕过。后续用 `.venv/bin/python -m pip` 安装目标项目的依赖。本仓库的 [requirements.txt](../../requirements.txt) 只是可选的科研工具包清单，不负责安装 PyTorch，也不替代目标项目自己的依赖清单。

已有 Conda 时也可以沿用项目的环境文件；需要新建时，先确认环境名和 Python 版本，再用 `conda create --name "$env_name" "python=$python_version"`。用 `conda run --name "$env_name" python --version` 验证；不依赖上一次 shell 的激活状态。若没有 Conda 而项目明确要求使用它，先与用户确认发行版、安装位置和安装来源。

## NVIDIA GPU：区分驱动、运行时、工具链

1. 在目标裸机运行 `nvidia-smi`。若查询失败，记录报错；可用 `lspci` 或 `dkms status`（如已安装）辅助诊断。不要把查询失败当作安装 CUDA Toolkit 的理由。
2. 如果只是运行 PyTorch，先按项目锁定版本或 [PyTorch 官方安装选择器](https://pytorch.org/get-started/locally/)选与目标驱动和 Python 兼容的构建，并装到项目环境。`nvidia-smi` 显示的 CUDA 版本不是本地 Toolkit 版本；仅运行预编译 PyTorch 通常不需要 `nvcc`。
3. 用**实际运行项目的同一个 Python** 验证 GPU 张量运算。例如，在目标项目中使用 venv 时：

   ```bash
   .venv/bin/python -c 'import torch; x = torch.ones(1, device="cuda"); print(torch.cuda.get_device_name(0), (x + 1).item())'
   ```

   使用 Conda 则通过 `conda run --name "$env_name" python` 运行同一检查。期待输出 GPU 名称和 `2.0`；CPU-only、导入失败、驱动失败都不算通过。
4. 只有项目需要编译 CUDA 代码时，才选已有 Toolkit。下面的命令只为本次执行设置环境变量，不改 `PATH` 的持久配置，也不改 `/usr/local/cuda`：

   ```bash
   bash skills/setup-bare-metal-linux/setup.sh cuda-exec "$toolkit_dir" nvcc --version
   ```

   将 `nvcc --version` 换成本次构建命令即可。需要交互地执行多条命令时，可以换成 `bash --noprofile --norc`，退出子 shell 后原环境不变。缺少合适驱动或 Toolkit 时，先按发行版、内核和 GPU 型号查官方安装说明并确认再操作。

## GNU Screen：可选安装配置

确认 `screen --version` 可运行。需要交互试用时，可由用户用本 skill 的 [screenrc](./config/screenrc) 启动命名会话，不改家目录的配置；agent 不要在无人值守的终端附加会话：

```bash
screen -c skills/setup-bare-metal-linux/config/screenrc -S session_name
```

用 `Ctrl+A` 后按 `d` 分离会话，用 `screen -ls` 查看，用 `screen -r session_name` 恢复。

需要持久配置时执行 `bash skills/setup-bare-metal-linux/setup.sh screen`。目标 `~/.screenrc` 不存在才创建；内容相同则不重写，已有不同配置或符号链接时保留并报错。已有配置需要合并时，先展示差异，由用户确认。

## Vim 和 Emacs：可选历史配置

仅在用户明确要求时试用。不自动安装编辑器或插件，不覆盖 `~/.vimrc`、`~/.vim`、`~/.emacs` 或 `~/.emacs.d`。这些配置包含旧版插件和外部工具的设置，先检查依赖，再决定是否手动合并。

- **Vim**：使用 [config/vim/_vimrc](./config/vim/_vimrc) 和同目录的 `plugin`、`autoload`。`_vimrc.bak` 是旧快照，不加载。下面的交互命令只为这一次启动指定配置和插件路径：

  ```bash
  vim_dir="$PWD/skills/setup-bare-metal-linux/config/vim"
  BOOTSTRAP_VIM_DIR="$vim_dir" vim -N -i NONE \
    --cmd 'let &runtimepath = escape($BOOTSTRAP_VIM_DIR, ",\\") . "," . &runtimepath' \
    -u "$vim_dir/_vimrc"
  ```

- **Emacs**：[config/emacs/_emacs](./config/emacs/_emacs) 依赖 `evil`、`color-theme`、`browse-kill-ring`、`autopair` 等旧包，并含 Windows 的 `plink` 设置。用 `emacs -Q` 启动后，确认这些包已在 `load-path` 且当前版本支持相应函数。用 `M-:` 求值 `(setq emacs-where "/path/to/config/emacs")`（换成实际绝对路径），再用 `M-x load-file` 加载 `_emacs`。不要把它直接替换为默认 init 文件。

## 结束时报告

按模块说明已配置、仅检查、未通过或跳过的项目，以及实际验证过的结果。没有目标 GPU 时，明确标记 GPU 运算未验证。
