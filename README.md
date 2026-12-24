# Bootstrap

Agent-ready setup workflows for development machines, with an emphasis on deep learning environments.

## Setup skills

| Target | Skill |
| --- | --- |
| Linux bare metal | [Git, Python/Conda, NVIDIA CUDA/PyTorch, GNU Screen, and optional editor configs](./skills/setup-bare-metal-linux/SKILL.md) |
| Windows 10/11 | [Weasel and Rime Ice input method](./skills/setup-rime/SKILL.md) |

Point your agent at [AGENTS.md](./AGENTS.md) and tell it which machine and components to configure. On the target Linux host, start with a read-only check:

```bash
bash skills/setup-bare-metal-linux/setup.sh check
```

The Linux skill bundles the historical Vim and Emacs configurations for opt-in use; it does not install them by default.
