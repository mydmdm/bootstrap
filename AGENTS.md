# Bootstrap agent entry points

Choose the skill for the **target** machine before executing setup commands:

| Target and task | Skill |
| --- | --- |
| Linux bare-metal development host: Git, Python/Conda, NVIDIA CUDA/PyTorch, GNU Screen, optional Vim/Emacs | [setup-bare-metal-linux](skills/setup-bare-metal-linux/SKILL.md) |
| Windows 10/11: Weasel and Rime Ice | [setup-rime](skills/setup-rime/SKILL.md) |

Read the selected skill first. Check the target OS and scope, and run only the requested modules. Do not apply historical editor dotfiles by default. Get confirmation before changing system packages, GPU drivers, or existing user configuration; report what was changed and what was actually verified.
