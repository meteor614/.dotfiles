# tuios

tuios 是日常主力复用器（agent sidebar + 可脚本化的 pane）。本文记录配置文件
`.config/tuios/config.toml` 的当前维护口径（基线 **tuios 0.14.0**）；自定义键位全表见
[KEYBINDINGS.md](KEYBINDINGS.md)，历次按版本复核的实测与排障存档见
[TUIOS_HISTORY.md](TUIOS_HISTORY.md)（回溯用，日常维护不必读）。

配置入口 `.config/tuios/config.toml` → `~/.config/tuios/config.toml`（daemon 与 client 共用）。

## 配置写回与符号链接

* **`config.toml` 由 tuios 写回，本仓库只审阅语义行、不逐行手写模板**。设置页（`ctrl+b ,`）、
  `tuios set-config`、`tuios keybinds free|unbind` 都会写它。当前版本 `set-config` / `keybinds`
  默认是**行级改写**（保留注释与符号链接），只有遇到无法按行修改的错误路径才退回整份重写。
* **写回仍有可能把符号链接换成普通文件**（`~/.config/tuios/config.toml` 一旦变成普通文件，
  仓库那份就不再更新）。`setup.sh check` 会报 `link mismatch`，`repair` 会备份并重链；
  改完配置顺手确认链接还在。
* **热重载只覆盖 appearance，且要求 inode 不变**；temp+rename 的写入（`sed -i`、多数编辑器、
  `git`/`jj` checkout）会让 watcher 失效，而 `[keybindings]` 只在 client attach 时读取。
  改完配置：`ctrl+b d` detach 再 attach。`tuios config apply` 两者都不重载，且在 pane 内运行
  会被拒（`apply-config is for the person`），要么在 tuios 外的终端跑，要么重启 daemon。
* `~/.config/tuios/themes/` 由 daemon 创建，属于本机状态，**不入库**；`setup.sh` 的链接、
  `check`、`prune` 都不管它。

## 瘦身与默认值

* **口径：`tuios config prune` + 只审阅语义行**。prune 是收敛的，删掉值等于默认值的键，
  保留注释、`[startup]`、`include` 和符号链接；先 `--dry-run` 看清单。日常 `set-config`
  不会把已删的默认值行加回来。
* **prune 按原始字符串比对，抓不到拼写别名**：如 `opt+`（注册表写 `alt+`）、子前缀表省略
  `ctrl+b ` 前缀的取消键等，会被误判为非默认值而留下，需要手工清理。`doctor` 确认本机
  `opt+` 与 `alt+` 等价。
* **空串零值不要留**：写回时可能填进 `window_title_position = ''`、颜色 `''`、`master_count = 0`
  这类结构体零值。空串是**生效配置**，运行时**不回落**到编译默认值，而 `set-config` 又写不进
  非法空串——正确做法是直接删行（= 默认值）或用 `set-config` 写合法值。
* **不要用 `tuios get-config` 审计文件**：它对所有键都报 `source = default` 并返回内置值。
  查某键来源用 `tuios config origin <key>`，或直接读文件；选项默认值用 `tuios list-options --json`
  （不含 keybindings）。
* 注意 `[dock]` 这类 region 列表是**整份替换**，少写一项就丢掉对应格子（如 `right` 里的
  `transfers`）。模式边框颜色刻意留空以跟随主题亮度；`[agents.approvals]` 是 file-plane 配置，
  不在 `list-options` / `set-config` 范围内，只能写文件。

## 键位审计与当前约定

* **leader 本仓库保持默认 `ctrl+b`，不写 `leader_key`**（0.14 起上游已支持 `[keybindings] leader_key`
  和设置页改 leader，不再「不可配置」；我们沿用默认，无需显式写这一行）。`tuios keybinds`
  的审计陷阱：
  * `list-custom` 只列**替换了默认键**的部分，漏掉纯新增键，又会被 `opt+`/`alt+` 拼写别名撑大；
    不能拿它做全量对账。
  * 准确对账方法：对比「空配置的 `tuios keybinds list --json`」与「当前配置的同名输出」，按
    `(scope, action)` 配对。健康状态看 `tuios keybinds doctor`（`CONFLICTS WITHIN TUIOS` 与
    `DROPPED BINDINGS` 应为空）。
  * `keybinds explain` 只认**单键**，传 `ctrl+b K` 这类 chord 一律回 `free`。
  * **不要用 `keybinds free` 探空闲键**——它对已绑定键会真的解绑并写文件，只用于确定解绑。
* **与上游默认值冲突的既定取舍**（升级后若行为变了先查这两条）：
  * `clear_scrollback` 绑在 **`ctrl+alt+c`**（global 层）；`Ctrl+b K` 已让回上游默认 `prev_agent`。
  * `Ctrl+b l` 让回上游默认 `last_pane`（0.14 起上游给 `last_pane` 补了 `Ctrl+b l`，顶掉了我们的
    `last_workspace = ['l']`，doctor 报 `NEW ACTIONS WITH NO KEY`）。0.14 复核已撤掉 `last_workspace`
    自定义键（`last_workspace` 回到无默认键，切 workspace 走 `Alt+1..9` / workspace 前缀等）。
  * 0.14 起 Inbox 更名/整合为 **Agents view**，配置表仍叫 `[keybindings.inbox]`、动作仍叫 `inbox_*` /
    `prefix_inbox`（`Alt+i` 与 `Ctrl+b i` 都打开 Agents view，Inbox 内的 crew map 用 `O`）。里面按 `q`
    关闭、`esc` 退一层（`inbox_escape`）、`Alt+i` 只负责打开（inbox scope 内是 dead）。
    0.11 时期 `inbox_close` 绑 `esc` 的做法已废弃，不要再加回。
  * 0.14 上游把 `ctrl+n` / `ctrl+p` 从 inbox scope 移除了：即使写进 `inbox_down`/`inbox_up`，
    `keybinds list --json` 与 `explain ctrl+n` 里也只剩 `j/down` 与 `k/up`。原先带 `ctrl+n/p` 的
    `inbox_down`/`inbox_up` 两行已删（有效行为不变，恢复上游默认）。
  * `send_to_workspace_1..9` 保留上游默认 `ctrl+alt+1..9`（送 pane 过去），切换 workspace 用 `Alt+1..9`。
  * `keybinds list --json` 能查到 `Ctrl+b U`（worktree 会话）、`Ctrl+b +`（新建任务卡）、
    `Alt+;`（路径选择器，会从 shell 手里拿走该键）等上游默认键，配置里无需重复写。

## 编辑器、OSC 133 与 pane shell

* **files 栏 Edit（`shift+enter`）**：`appearance.sidebar.editor = "tuios-editor"` 指向仓库的
  `bin/tuios-editor`（`.md`/`.markdown` 交给 `leaf`，其余回落 `$VISUAL`/`$EDITOR`）。tuios 只支持
  配一个编辑器，没有按扩展名分派的规则。`setup.sh` 把 `bin/` 下的脚本链到 `~/bin`，daemon 的
  PATH 含 `~/bin`，所以配置里写裸名即可。
* **OSC 133 命令标记**：`.config/shell/common.sh` 已提供 `A`/`B`/`C`/`D;<status>` 标记（没有它
  `tuios run` 会报 `no_shell_integration`）。tuios 0.13 的 `[shell] integration` 保持默认 `auto`
  即可——daemon 生成的 shim 会探测用户已发的标记并让出，不会双发。验证用 `tuios doctor shell`，
  只对新开的 pane 生效（detach/attach 不会重建已有 shell）。
* **`appearance.preferred_shell` 留空时跟随「起 daemon 那个进程」的 `$SHELL`**：不是
  `/etc/passwd` 登录 shell，也不是 client 的环境变量（例如 daemon 由 cron 的 bash 脚本拉起时，
  pane 就全是 bash，从 zsh 里 attach 也改不过来）。要么在启动脚本里用登录 shell 的绝对路径注入
  `SHELL=… tuios …` 后重启 daemon（`tuios restart-server` 会停掉各 pane 程序再拉新 shell），
  要么在 pane 里临时 `exec zsh`。
  * `preferred_shell` 若显式写值，**必须是可执行的绝对路径**（裸名 `zsh` 会静默回落成 bash）；
    因各机 zsh 路径不同，跨机的仓库配置里保持留空，不钉死路径。

## Agent 集成与状态清理

* 每个 pane 都会注入 herdr 兼容环境（`HERDR_ENV=1` 等），同时接入了更细的原生 `tuios agent-hook`。
  `setup.sh --only tuios` 只为 `claude-code` / `qoder` / `pi` 跑官方 `tuios integration install`
  （`check` 模式只读跑 `integration status`）。codex / opencode / kimi 不在自动安装范围内，
  需要时手动跑 `tuios integration install …`（会改写 `$HOME` 下 harness 配置，需单独确认）。
* reasonix 的手写 herdr hook 已退役，pane 状态由 `common.sh` 的 wrapper 直接调 `tuios agent-hook`
  上报；pi 使用官方扩展接入。
* **pi 退出后的 ghost 行已在上游修复（v0.13.3，PR #2169）**：pi 退出 / `kill -9` 后 daemon 会在
  约 2s 内 lapse 掉 `agent_state`。本仓库曾用的兜底扩展 `tuios-clear-on-exit.ts` 已删除，
  **不要再加回第二套清理机制**。三条例外备查：
  * daemon 原地升级（见下）前就已残留的 ghost 行不会回溯自愈——在该 pane 再跑一次 agent 或手动
    `tuios set-agent-state none` 清掉；判断口径看 `tuios explain-agent-detect` 的 verdict。
  * agent 跑在嵌套 tmux/zellij/herdr 或容器里时，pane foreground 不是 shell，按上游设计不清行。
  * `tuios agent-hook pi` 本身没有 `SessionEnd` 映射，清理完全依赖 daemon 的进程退出 lapse。

## 升级与其他注意点

* **`tuios daemon upgrade` 是原地 re-exec**：pid 和 `ps -o lstart` 都不变，`/proc/<pid>/exe`
  也不带 `(deleted)`。确认版本看 `tuios list-verbs` 首行 banner（如 `daemon 0.13.3`）或实际行为。
* **bell 链路现状**：`notifications.bell = "both"` 会把 bell 转发给宿主 Ghostty，但本机
  `.config/ghostty/config` 是 `bell-features = no-system,no-audio,no-attention,no-title,no-border`
  且系统无音频播放器（`paplay`/`aplay` 等缺失），所以 `sound_mode = "bell"` 不会真的出声。
  要听声需同时放开 Ghostty 的某个 bell 特性并设 `sound = true`；不要改成 `sound_mode = "audio"`。
* `worktree.path` 模板 `'../{{ repo }}_worktrees/{{ branch | slug }}'` 语法尚未目验：第一次
  `Ctrl+b U` 若报错，删掉该行即回退默认 `$XDG_DATA_HOME/tuios/worktrees/<repo>/<branch>`。
* 跨大版本升级后建议重查一次 `tuios keybinds doctor` 和新增默认键（上游会给新动作发默认键并
  顶掉旧自定义绑定），以及 `list-options` 里的废弃/改名选项。
* **0.14 默认行为变化备查**：
  * `shell.slow_command_seconds` 新增且默认 `15`：shell 命令跑超 15s 结束后弹 toast + 写一条进 Agents view，
    嫌吵可设 `0` 或调大（本次复核未改，保留默认）。
  * 上游 `command_palette` 默认改成 `Ctrl+P`，但本仓库已显式设 `command_palette = ['ctrl+alt+p']`，
    实测 `keybinds explain ctrl+p` 为 `forwarded to the pane`（`Ctrl+P` 仍归 zsh，`Ctrl+b P` 也在）。
  * `tuios run --` 后多个参数现在逐个原样保留（不再拼成 shell 串）；要用管道或 `&&` 需整段加引号传成一个参数。
  * 普通 `clear` 保留历史（`Ctrl+b [` 可回看清屏前输出）；`Ctrl+Alt+c`（`clear_scrollback`）仍连屏幕上方一起清。
  * `startup.release_notes = false` 可关升级后首屏弹的 release notes（默认 `true`，未改）。
