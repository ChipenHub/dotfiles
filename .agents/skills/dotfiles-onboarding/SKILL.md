---
name: dotfiles-onboarding
version: 1.0.0
description: "管理本仓库 dotfiles：迁移已有配置、检查敏感内容并维护 Stow 白名单。"
---

# dotfiles 配置追踪（新增或变更）

## 使用时机
- 用户要求把某个工具/应用的本地配置加入本仓库管理。

## 执行原则
1. **只修改仓库源文件**：已由 `~/dotfiles` 管理的配置必须修改仓库内对应路径，不要直接修改家目录下的安装目标；先检查符号链接或硬链接关系。
2. **先判断来源位置**：一定先确认家目录下真实配置文件是否存在，再决定是否追踪。
3. **先审查隐私**：如果配置文件里有密钥、token、个人敏感路径、或你不想同步的机器特有内容，先停止并请用户确认，不要直接迁移。
4. **路径映射**：将配置按家目录相对路径放到仓库。
   - `$HOME/.config/broot/conf.hjson` -> `.config/broot/conf.hjson`
   - `$HOME/.cache/...` -> `.cache/...`
5. **不追踪自动生成的状态文件**：诸如安装标记、运行时缓存、会变化的临时文件不要直接追踪（例如 `broot/launcher/installed-v4`）。
6. **维护安装范围**：`.stow-local-ignore` 列的是仓库里不安装的文件；只有新增仓库文件不该安装时才需要加一行。`./.install.sh` 无参数运行，同步所有配置；只迁移配置时不要顺手执行全量安装。Stow 报告冲突时，由用户先处理冲突项。
7. **安装后校验**：检查目标是否已链接到仓库，并确认程序生成的运行时文件仍被 Git 忽略。

## broot 示例

### 追踪内容
- `.config/broot/conf.hjson`
- `.config/broot/verbs.hjson`
- `.config/broot/skins/*.hjson`

### 处理说明
- 不追踪 `~/.config/broot/launcher/installed-v4`（为运行时状态文件）。