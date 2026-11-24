# tuios

tuios 是日常主力复用器（agent sidebar + 可脚本化的 pane）。本文记录其配置文件
`.config/tuios/config.toml` 的维护口径；自定义键位见 [KEYBINDINGS.md](KEYBINDINGS.md)。

配置入口 `.config/tuios/config.toml` → `~/.config/tuios/config.toml`（daemon 与 client 共用）。
以下口径核对于 **tuios 0.9.1**；文末「0.10.1 复核」为 2026-10-23 的增补与修正。

* **`config.toml` 是 tuios 写回的文件，本仓库只审阅、不逐行手写**。设置页
  （`ctrl+b ,`）、`tuios set-config`、`tuios keybinds free|unbind` 都会写它；0.8.x
  的写回会重写整份模板并钉回全部默认值，**0.9.1 起改为行级改写**——实测对全量模板跑
  `set-config appearance.gap 3`，diff 只有 `gap` 那一行，手写注释原样保留，符号链接
  不受影响。整份重写只剩错误路径（`tuios cannot change the lines of …` /
  `tuios cannot remove … without writing the whole file again`）。
* **files 栏的 Edit（`shift+enter`）走 `appearance.sidebar.editor`，本仓库把它指向
  `bin/tuios-editor`**：`.md` / `.markdown` 等交给 `leaf` 阅读器，其余文本文件回落
  到 `$VISUAL` / `$EDITOR`（本机 `EDITOR=nvim`）。tuios 0.9.x 只能配**一个**编辑器，
  没有按扩展名的规则；文件行菜单（`m`）和 sidebar 键位表里也没有「查看 / 用…打开」
  这类 action，所以「查看 vs 编辑」只能在包装脚本里分派，leaf 内按 `e` 仍可交给它
  自己的外部编辑器。`setup.sh` 会把 `bin/*` 链到 `~/bin`，daemon 的 PATH 里有 `~/bin`，
  配置里写裸名 `tuios-editor` 即可，不必写机器相关的绝对路径。
* **瘦身用 `tuios config prune`，它是收敛的**。删掉值等于默认值的键，保留注释、保留
  `[startup]`、保留符号链接；之后日常 `set-config` / `keybinds` 改写不会把它撑回去
  （实测 653 → 193 行，连续改 appearance / theme / 键位后仍停在 197 行）。改动前先跑
  `--dry-run` 看清单。默认值对照：标量项 `tuios list-options --json`（216 项，不含
  keybindings），键位 `tuios keybinds list-custom`。
* **但 prune 不删「值不等于默认值」的行**，其中有一批是写回时填的结构体零值：
  `appearance.selection.*` 的七个颜色、`window_title_position = ''`（默认 `'top'`）、
  `startup.layout = ''`（默认 `'bsp'`）、`tiling_scheme = ''`（默认 `'spiral'`）、
  `master_position = ''` / `master_count = 0`、`zoom_size = 0`（默认 `95`）、
  `kitty_placeholders = ''`（默认 `'auto'`）、`sidebar.file_delete` / `folder_click` /
  `agent_rest_fold = ''`。这些键的「合法值」集合里没有空串，所以 `set-config` 写不进
  空串、只有整份模板才会带上它们。已实测非法值不会让整份文件被拒绝（同文件的
  `show_clock` 照样生效），文件头注释里「does not apply a file that has an error」
  对标量选项不成立。**尚未验证空串在运行时是否回落到默认值**——要在真机上确认 copy
  mode 选区有没有底色；确认回落则这批行纯属噪音，删不删都不改语义。
* **`tuios get-config` 不能用来审计这个文件**。它对所有键都报 `source = default` 并
  返回内置默认值，哪怕 daemon 明显在用配置里的值（实测 `show_ram = true` 时 dock 画出
  RAM，而 `get-config` 仍报 `false` / `default`）。查某键由哪个文件设置要用
  `tuios config origin <key>`，或直接读文件。
* **`[dock] left` 曾是刻意写出的默认顺序**：Dock 顶端的当前模式由内建 `mode` 组件显示
  （窗口管理 / terminal / copy / sidebar / hints / tiling 及其下一个分割方向），它
  默认就在 `left` 首位。显式写是为了抗住后续手动增删——region 列表是整份替换，不写就
  会退回默认顺序。`center` 故意留空，跟默认。
  （2026-10-23 更新：整份写回已把这条丢弃，**不再手工维持**；`left` 缺席时按内建默认
  顺序绘制，与当初写死的顺序一致，无行为差异。见文末「0.10.1 复核」。）
* **写回可能把符号链接换成普通文件**。tuios 改写的是 `~/.config/tuios/config.toml`
  这条指向仓库的链接；一旦它被替换成普通文件，仓库里那份就再也不会更新。
  `setup.sh check` 会报 `link mismatch`，`repair` 会备份并重链——前提是你想起来跑。
  （实测 0.9.1 的 `prune` / `set-config` / `keybinds` 都不破坏链接，但别把它当保证。）
* **热重载只覆盖 appearance，且要求 inode 不变**；temp+rename 的写入（`sed -i`、
  多数编辑器、`git`/`jj` checkout）会让 watcher 失效，而 `[keybindings]` 本来就只在
  client attach 时读取。改完这里：`ctrl+b d` detach 再 attach。`tuios config apply`
  两者都不重载。
* **leader 是内建的 `ctrl+b`，不可配置**（`tuios keybinds explain ctrl+b` 会说明这一点，
  所以 `keybindings.leader_key` 这类行纯属噪音）。自定义/新增键位见
  [KEYBINDINGS.md](KEYBINDINGS.md)；复核口径要注意：`tuios keybinds list-custom` 只列
  **替换了默认键**的部分，新增键（`alt+f`、`ctrl+alt+t`/`alt+n`、`ctrl+alt+z`、`alt+o`、`alt+v`、`alt+/`、`alt+g`、`alt+i`、`super+k`、`ctrl+alt+p`、prefix 的 `l`、copy mode 的 `p`）不计数，
  要用 `tuios keybinds doctor` 或 `keybinds explain <key>` 确认。瘦身时只按
  `list-custom` 对账会丢掉新增键，这是一个已经踩过的坑；**全量模板下它还会反向失真**：
  模板把 `opt+` 拼写钉进文件而默认注册表用 `alt+`，拼写别名行被全数计成自定义
  （2026-10-23 实测 33 行，多为 `opt+1..9`/`alt+` 一类）。准确总数用「空配置的
  `tuios keybinds list --json`」对比「当前配置的同名输出」，按 `(scope, action)` 配对。
* **OSC 133 命令标记由 `.config/shell/common.sh` 提供**（`A`/`B`/`C`/`D;<status>`）。
  daemon 自己 fork pane 的 shell，Ghostty 注入的 shell integration 到不了这一层；
  没有标记时 `tuios run` 会以 `no_shell_integration` 直接拒绝。验证用
  `tuios doctor shell`，且只对新开的 pane 生效——shell 在 pane 创建时 fork，
  detach/attach 不会重建它。
* `~/.config/tuios/themes/` 由 daemon 创建，**不入库**：`setup.sh` 逐子项链接
  `.config/*`，这个目录既不会被 link，`check`/`prune` 也不管它；`import-theme`
  导入的主题 json 属于本机状态。
* **agent 状态接入**：tuios 每个 pane 都注入 herdr 兼容环境（`HERDR_ENV=1`、
  `HERDR_SOCKET_PATH` 等），所以 herdr 的 hook 在 tuios 里本来就能打通；但原生
  `tuios agent-hook` 提供更细的状态（done 带末行摘要、needs_input 分类、activity
  ring）。claude-code / qoder / pi 用官方条目，由 `setup.sh --only tuios` 执行
  `tuios integration install` 写入（`check` 模式只读跑 `integration status`）；
  卸载用 `tuios integration uninstall`，它只删自己带版本标记的条目。
  reasonix / codebuddy 的手写 herdr hook 适配已退役（2026-10）：reasonix 只剩
  `config.toml`，pane 状态由 `common.sh` 的重命名 wrapper 直接调
  `tuios agent-hook` 上报；codebuddy 不再接入状态。
  pi 不需要额外兜底扩展（0.13.2 那个 ghost 行 bug 已由上游 PR #2169 在 v0.13.3 修掉，见
  「0.13.2 / 0.13.3 复核」）。

## 0.10.1 复核（2026-10-23）

* daemon 与 CLI 均为 0.10.1（`tuios list-verbs`（无参数）banner：
  `daemon 0.10.1, control protocol v1`）。
* **文件已被整份模板写回**：654 行全量模板，prune 后的 ~197 行状态丢失；整份写回只保
  与默认不同的内容，`[dock] left`/`center` 的刻意写法被丢，`right` 因顺序与默认不同而
  幸存。**维持口径改为不对抗**：不再跑 `config prune`、不再手工补 `left`，仓库只审阅
  语义行；`left` 缺席时 dock 按内建默认顺序绘制，与当初写死的顺序一致，无行为差异。
  行级写回（`set-config` / `keybinds`）在 0.10.1 实测仍成立：往文件里不存在的键写入
  （如 `workspaces.new_window_when_empty`）也只插入对应行（654 → 658 行），不触发整份
  重写。
* **空串悬案定案**：`tuios get-config appearance.selection.bg --json` 报
  `value: "", source: "config"`——空串是生效配置，运行时**不**回落到编译默认
  （`#45475A` 不生效）。渲染层空串的实际表现（copy mode 选区有无底色）仍未目验；要修
  某一条，正道是 `set-config` 写入合法值（如槽位名），prune 和手工删行都不在口径内。
* `keybinds list-custom` 在全量模板下膨胀（实测 33 行，大量是 `opt+`↔`alt+` 拼写
  别名），不能再用作对账；见上文 leader 条目。

## 0.11.0 复核（2026-10-26）

daemon 与 CLI 均为 0.11.0（`tuios list-verbs` banner：`daemon 0.11.0, control protocol v1`），
integration 全部 current（claude-code v3、pi v2、opencode v5、codex/kimi v1）。

* **空串零值已清**。上一轮留下的结构体零值（`window_title_position`、`master_position`、
  `master_count = 0`、`tiling_scheme`、`zoom_size = 0`、`kitty_placeholders`、
  `sidebar.folder_click`、`sidebar.file_delete`，以及 `[appearance.selection]` 的七个颜色）
  全部删行。口径：这些键的合法值集合里没有空串，删行=默认值，比赌"空串回落到默认"干净。
  同时删掉两个废弃键 `appearance.hide_clock`（被 `show_clock` 取代）和
  `appearance.sidebar.workspaces`。
* **0.11.0 改了 keybind 默认值，会反向影响老配置**：`send_to_workspace_1..9` 新增默认键
  `ctrl+alt+1..9`（送 pane 过去、人留在原地）。它与 herdr 的同键语义相反，但与
  `Ctrl+Alt` = 结构操作层的分层一致，所以保留默认不重绑，切换仍走 `Alt+1..9`。
  `inbox_deny_reason = ['n']` 被上游丢弃（`n` 改为新建 agent，拒绝理由移到 `R`），
  该行已删；`terminal_paste_host` 补回 `middle`（旧模板把上游新增的 `middle` 挡掉了）。
* **新增两条直达键**：`ctrl+b K` → `clear_scrollback`（新动作，无默认键；不走 `super+k`，因为
  Ghostty 里 `super+k` 已绑 `goto_split:top`），`alt+g` → `goto_picker`（新的 go-to 表，默认只有
  `Ctrl+b G`）。前者在 prefix 表、后者在 `[keybindings.global]`，`tuios keybinds doctor` 确认无冲突，
  `tuios keybinds list --json` 能看到两条都注册成功；`alt+/`（choose_tree，带预览的树）与之分工见
  [KEYBINDINGS.md](KEYBINDINGS.md)。注意 `keybinds explain` 只认**单键**，传 `ctrl+b K` 这种 chord
  会一律回 "free"，对账 prefix 键要用 `keybinds list --json` 或 `keybinds doctor`。
* **`[agents.approvals]` 已开**（`enabled = ["claude-code", "opencode"]`，`hold_seconds = 120`）：
  权限提示进 Inbox，`a`/`A` 批准、`R` 拒绝并给理由。它是 **file-plane 配置**，不在
  `list-options`、`set-config` 改不了，只能写文件。注意 `tuios config apply` 在 pane 内运行
  会被拒（"apply-config is for the person"），要么在 tuios 外的终端跑，要么重启 daemon。
* **`appearance.frame_panels = true` / `popup_dim = 30`**：大面板（palette、切换器、Inbox、
  设置页）跟随 `border_style = 'rounded'` 加框，普通 popup 背景压暗 30%（与 `modal_dim` 一致）。
* **`[appearance.sidebar]` 的 subagent 行已开**（`subagent_collapse = "expanded"`、
  `subagent_max_rows = 6`、`subagent_hide_finished = "30s"`）。数据来自 Claude Code 的
  `SubagentStart`/`SubagentStop` hook，pi 的 subagent 目前不进这个列表。
* **`[dock] right` 补 `transfers`**：region 列表是整份替换，不写就永远看不到链路传输格子。
* **模式边框不显式设色**：0.11.0 默认已经是 window = 主题青色、terminal = 主题绿色，
  且亮度会自动错开。设成 hex 会丢掉 theme-following，设成角色名会丢掉亮度调整，所以留空。
* **bell 链路**：`notifications.bell = "both"`（dock toast 保留 + 转发给宿主终端）。
  `.config/ghostty/config` 是 `bell-features = no-system,no-audio,no-attention,no-title,no-border`，
  即宿主把 bell 全部静音，所以现在转发过去也无副作用；本机也没有任何音频播放器
  （`paplay`/`aplay`/`ffplay`/`afplay` 全缺），因此 `notifications.agent.sound_mode = "bell"`
  只有在放开 Ghostty 的某个 bell 特性并置 `sound = true` 后才会真的响。要听声就改这两处，
  不要改成 `sound_mode = "audio"`（没有播放器，只会在 client 启动时报配置警告）。

## 0.13.2 复核（2026-11-16）

daemon 与 CLI 均为 0.13.2（`tuios list-verbs` banner：`daemon 0.13.2, oldest supported 1`），
`tuios doctor shell` 全部 pane 都报 mark。从 0.11.0 到这里跨了 0.12 / 0.13 两个大版本：
`list-options` 从 216 项涨到 351 项，`tuios keybinds list --json` 现在有 729 条动作记录
（含各 scope 的同名动作），新增功能面见文末。

### 写回行为：行级，0.10.1 的整份重写没有复现

* 实测 `tuios set-config appearance.scroll_lines 4` → `git diff` 只有那一行，文件字节数不变
  （18844）、注释与符号链接都在；再写回 `3` 后 `git status` 干净。
* `tuios keybinds free` 同样是行级：误操作时对已绑定键执行会**真的解绑并写文件**
  （实测往 `[keybindings.window_management]` 追加 `next_agent = []` / `prev_agent = []`），
  当时用 `jj restore` 复原。**探空闲键不要用 `keybinds free`**，用
  `tuios keybinds list --json` / `doctor`；`free` 只在确定要解绑时用。
* 结论：`prune` 瘦身之后不会被后续日常写入撑回去，可以重新采用「prune + 只审阅语义行」的口径。

### 瘦身：669 → 241 行

* `tuios config prune --yes` 删掉 345 个等于默认值的键（其中 256 条是键位），669 → 292 行，
  保留注释、`[startup]`、`include` 列表与符号链接（`~/.config/tuios/config.toml` 仍是链接）。
* **prune 抓不到的残留**，因为它按**原始字符串**比对，而我们文件里的拼写与注册表不同，
  于是又有 51 行是手工清的（292 → 241）：
  * 22 条 `opt+` 拼写行（`switch_workspace_*` / `move_and_follow_*` / `preselect_*`）——
    注册表写 `alt+`，`doctor` 明确说本机 `opt+` 读作 `alt+`，所以这些行纯冗余，已手工删。
  * 7 条子前缀的取消键（`window_prefix_cancel` 等）与 `tape_prefix_manager`——config 里省略
    `ctrl+b ` 前缀，注册表带，所以字符串不等，同样是默认值，已手工删。
  * `layout_prefix_cancel`、`terminal_exit_mode = ['opt+esc']`（= 默认 `alt+esc`）同理。
  * `dock_workspace_tooltip` / `dock_pill_caps` / `focus_follows_mouse` / `[spotlight] enabled`
    这几个 prune 没认出来的默认值，以及 prune 留下的空表（`[keybindings]`、
    `[dock.clock]`、`[notifications.agent.states]`）与空行。
* 剩下的 `[keybindings.prefix_mode]` 等表里还有十几条「显式钉回默认值」的行（`prefix_help`、
  `prefix_settings`、`split_*` 等），无害，暂不继续削。
* 复核对账：删前后各跑一次 `tuios keybinds list --json`，`(scope, action)` 集合完全一致、
  只差 `opt+`→`alt+` 拼写，说明瘦身零行为变化。

### 键位回归：0.13 的默认键撞上我们的自定义

* **`prev_agent` 拿到默认 `Ctrl+b K`**（与 `Ctrl+b J` 配成一对），正好撞上我们 0.11 手绑的
  `clear_scrollback = ['K']`。`doctor` 报 `NEW ACTIONS WITH NO KEY: prev_agent`——它把新动作
  静默留在无键状态。**处置：K 让回上游，`clear_scrollback` 挪到 `Ctrl+Alt+c`**（global 层，
  清 scrollback 属于结构/破坏性操作；`keybinds list --json` 确认 global 可以承载这个动作）。
  prefix 单键现在只剩 `Y`/`h`/`y` 空闲，以后再加 prefix 键必须先腾位置。
* **`inbox_close` 的 `esc` 被新动作 `inbox_escape` 顶掉**（`doctor` 的 `DROPPED BINDINGS`），
  且 `alt+i` 在 inbox scope 里是 **dead**（全局 `prefix_inbox` 优先）。也就是说 0.11.0 记录的
  「Inbox 内按 Alt+i 关闭」**不再成立**。处置：删掉整条 `inbox_close` 行（回到默认 `['q']`），
  关闭走 `q`，退一层走 `esc`（`inbox_escape`：先退区域 → 退搜索 → 关视图），`Alt+i` 只负责打开。
* `tuios keybinds doctor` 现在报 `CONFLICTS WITHIN TUIOS: none`，`DROPPED BINDINGS` 为空。
* 0.13 新增、**不用改配置就生效**的默认键：`Ctrl+b U`（worktree 会话）、`Ctrl+b +`（新建任务卡）、
  `Ctrl+b u`（跨机传输面板）、`Ctrl+b I`（会话 note）、`Ctrl+b M`（mail）、`Ctrl+b ]`（paste buffer）、
  `Alt+Shift+J/K`（window 模式下一个/上一个 agent）、`Alt+;`（terminal 模式路径选择器，会把
  `Alt+;` 从 shell 手里拿走）。
* 仍未绑定、值得以后考虑的四条（本次按用户要求不动）：`send_prefix`（`Ctrl+b Ctrl+b`，
  给嵌套 tmux/herdr 透传 leader）、`reload_config`（`Ctrl+Alt+r`，改配置后不必重新 attach）、
  `restart_daemon`（`Ctrl+Alt+Shift+r`）、`toggle_mouse`（`Ctrl+Alt+m`）。
  另有 `hold_window_mode`（按住即进入 window 模式）仍是 `[keybindings.mode_control]` 的空位。

### pane 用哪个 shell：`appearance.preferred_shell` 空着就跟 daemon 的 `$SHELL`

* **0.13 里这条叫 `appearance.preferred_shell`**（旧版的顶层 `preferred_shell` 已并入
  `[appearance]`；`tuios list-options appearance` 的说明是 "Shell that new panes run. Empty
  picks one for your platform."）。留空**不是**用 `/etc/passwd` 的登录 shell，也**不是**用
  attach 进来的 client 的环境，而是跟随**起 daemon 的那个进程**的 `SHELL`。
* **这是本机踩过的坑**：daemon 是 cron 的 `bash ./syn.sh --tmux` 里起的 `tuios ssh`
  （`tuios.sock.pid` 指向它，`/proc/<pid>/environ` 里 `SHELL=/bin/bash`），于是它 fork 的每个
  pane 都是 `/bin/bash --rcfile ~/.local/state/tuios/shell-integration/<hash>/bash/tuios.bash`；
  之后再从 zsh 里 attach 一个 `tuios` client 也改不过来。之前长期是 zsh，只是那会儿 daemon
  恰好由 zsh 上下文启动，所以问题一直没暴露。**改登录 shell 解决不了这个**：`getent passwd`
  里早就是 `/usr/bin/zsh`，daemon 根本不读 passwd，它只继承启动时的 `$SHELL`。
* **修法（机器本地，不是仓库里）**：让 daemon 拿到登录 shell 的 `$SHELL`。已在
  `~/syn.sh` 的 `start_tuios_ssh()` 里落地：起 `tuios ssh` 前用 `getent passwd` 取登录 shell（macOS
  回退 `dscl`，都没有则用 `$SHELL`，不可执行则 `/bin/sh`），以 `SHELL=… tuios ssh …` 的方式注入
  到 daemon 的环境里；crontab 的 `SHELL=/bin/bash` 保持不变。日志里会多一行 `pane 的默认 shell:`。
  改完 daemon 必须重启才生效（`tuios restart-server` 会停掉每个 pane 的程序再拉新 shell），
  已经开着的 bash pane 也不会自己变 zsh；临时办法是在 pane 里 `exec zsh`。
* **别把绝对路径钉进 `[appearance]`**：`preferred_shell` 只认得可执行的**绝对路径**，写裸名
  `zsh` 会静默回落成 bash（实测：`preferred_shell="zsh"` → pane 是
  `/bin/bash --rcfile …`；`"/usr/bin/zsh"` → pane 是 `/usr/bin/zsh`）。而 zsh 的位置各家不同
  （macOS `/bin/zsh`、Homebrew `/opt/homebrew/bin/zsh`），仓库这份配置是跨机的，钉死就绑了机器。

### shell 集成：0.13 自己也会注入 OSC 133，但不会双发

`doctor shell` 会提示 "tuios sets this up for you… Your files do not change"。实现是在
`~/.local/state/tuios/shell-integration/<hash>/` 生成垫片：zsh 经 `ZDOTDIR`、bash 经 `--rcfile`
把标记加上去，而生成的 `tuios.zsh` 会**先探测用户自己（即 `common.sh`）已经发过哪些标记，
再把那些让出来**。所以 `[shell] integration` 保持默认 `auto` 即可，不需要改成 `off`，
`common.sh` 那份仍然同时服务 Ghostty / kitty / zellij。

### pi 退出后仍留在 agent 列表（0.13.2 的 daemon bug，0.13.3 已修）

* **现象（0.13.2 稳定复现）**：pane 里的 pi 退出后，该 pane 仍以最后的 `idle`/`done` 状态留在
  `tuios list-agents` 和 rail 的 agent 行里；`explain-agent-detect` 已经说 "This pane is at its
  shell prompt. It runs no agent"，`list-windows.at_prompt` 也是 `true`，但 `agent_state` 一直是
  `idle`，`evidence_age_ms` 只增不减，等再久也不清（`appearance.sidebar.agent_rest_fold = 1h`
  只是把 idle/unknown/done-seen 的行折叠成一行，行本身不消失）。`/quit`、`Ctrl+D`、`SIGTERM`、
  `SIGHUP` 都这样。
* **根因在 daemon，不在 pi 集成**：hook 上报的 state 本该在「harness 进程没了、pane 回到
  shell」时 lapse（`docs/AGENT_STATE.md` 的 *Losing an agent*）。插件式上报（pi v5 用
  `agent-hook-event` socket）把 `harness_pid` 从**调用者的父进程**开始走 ancestry，算成了 pane
  shell 的父进程 = tuios daemon 自己，于是 `harnessProc.exited()` 永远不成立、claim 永远不
  lapse。claude-code / codex 走 `tuios agent-hook` 子进程，路径本来就是对的。A/B 实测吻合：
  `TUIOS_SOCKET= pi`（回落到子进程路径）退出后 2s 自动清，默认 socket 路径则一直留着。
* **附带事实**：`tuios agent-hook pi` 没有 session 结束映射（只有 `session_start`→idle、
  `agent_start`→working、`agent_settled`→done、`ui_prompt_start`→needs_input、
  `ui_prompt_end`→idle；`SessionEnd` 回 `event not mapped`），而 claude-code / codex / kimi /
  qwen 的 `SessionEnd` 都会报 `state none`。所以 pi 的清理完全依赖上面那条 lapse。
* **修法**：上游 PR #2169（`ProcessAt`：插件类上报从调用者自身开始走 ancestry）已随 **v0.13.3**
  发布。发版前本仓库曾用 `.pi/agent/extensions/tuios-clear-on-exit.ts` 在 `session_shutdown`
  时补一次 `set-agent-state none` 作为兜底；0.13.3 验证通过后已删掉该扩展与 `setup.sh` 里的
  链接，不再维护第二套机制。

### 本次采纳的选项改动

* `appearance.confirm_close = 'busy'`（默认 `never`）：`Ctrl+b x` 在运行中 agent 的 pane 上会先确认。
  与已有的 `confirm_quit = true` 一起堵住"手滑关掉 agent"。
* `daemon.keep_awake = 'agents'`：agent 干活时不睡（显示器仍可锁）。本机 WSL 上才有意义。
* `[worktree] path = '../{{ repo }}_worktrees/{{ branch | slug }}'`：对齐本机既有约定
  `~/work/<repo>_worktrees/<branch>`。**模板语法尚未目验**——第一次 `Ctrl+b U` 若报错，删掉这行
  即回到默认 `$XDG_DATA_HOME/tuios/worktrees/<repo>/<branch>`。`worktree.setup` 留空
  （本机 Go 仓库没有 mise/依赖安装步骤）。
* 删掉的默认值噪音：`appearance.kitty_placeholders = ''`（非法值，合法集只有 auto/on/off，
  等于把 kitty 占位图渲染关掉）、`daemon.agent_detect_seconds = 0`（0 就是默认 2）、
  `debug.show_key_events = true`（调试遗留）、`sidebar.agent_rest_fold = 'off'`（回到默认 `1h`，
  否则 agent 行永久堆积）、`[keybindings] leader_key`（leader 内建不可配）。

### 影响老配置的默认值变化（写在这里备查）

`appearance.sidebar.position` 默认改为 `right`（我们仍钉 `left`）、`appearance.confirm_close`
默认 `never`、`appearance.copy_on_select = true`、`appearance.link_click = 'both'`、
`appearance.focus_wrap = false`、`appearance.alt_drag = true`、`appearance.cell_frames = 'all'`
（每帧走 diff 单元格直写，个别终端出残影时用 `TUIOS_CELL_FRAME=0`）、`panes.drag_and_drop = false`
（kitty OSC 72）、`shell.integration = 'auto'`、`startup.open_default_window` 默认 `false`、
`sidebar.agent_rest_fold` 默认 `1h`、`notifications.bell` 默认 `toast`、`motion.*` 接管了
`appearance.motion`/`workspace_transition` 那批旧键。

### 新功能面（0.12 / 0.13）

* **任务卡与派发**：`tuios task`（todo→plan→doing→verify→review→shipped→done）、Inbox 内 `b`
  看板、`Ctrl+b +` 新建卡、`Ctrl+t` 切派发模式、`Ctrl+x` 暂停派发；`--project` 按仓库 origin 共享，
  可跨机器领取。
* **多机**：`[hosts]` 表 + `tuios hosts` / `cp` / `transfers`（`Ctrl+b u` 面板、dock `transfers`
  格子）、`worktree new --host`、`new_window_on_host`、`--machine` 任务卡。
* **worktree 舰队**：`tuios worktree`（`Ctrl+b U`）、`fan`（一条 prompt 铺开到多个 worktree）、
  `delegate`（子 agent 结果走 mail 回来）、`ship`（commit/PR）、`review`（`Alt+v`，分块 stage）、
  `checkpoint`（按 turn 存取）。
* **agent 协作**：mail / `send-agent-message` / `queue` / `ask-human` / `ask-agent` /
  `pane-grants` / `set-agent-quiet` / `agent-log` / MCP server（`tuios mcp`）。
* **展示与自动化**：`tuios tml`（表单/看板/结果页）、`mermaid`、`plugins`、
  `[hooks]`（`after-new-worktree`、`after-settle` 等，file-plane 配置，不在 `list-options` 里）、
  `popup`、`pip`、`record-pane`（asciicast）、`tape`。
* **上手**：`tuios tutor`（交互教程，basics 9 步约 4 分钟，不读配置不动本机）、
  `tuios --skill`（给 agent 用的驱动文档，已落在 `~/.agents/skills/tuios`）、
  `tuios keybinds preset tmux` + `cheatsheet tmux`（整套 tmux 键位预设，我们不用，但可当对照表）。

### 待办

* **integration 全部落后**：`tuios integration status` 报 claude-code / codex 仍是"每事件 fork
  一个进程"的旧式 hook，opencode v5 → 本版 v7，pi v3 → 本版 v5，kimi 写的文件路径已不是
  `.kimi-code/config.toml`。`setup.sh` 的 `install_tuios_integrations` 只覆盖
  `claude-code` / `qoder` / `pi`，codex / opencode / kimi 需要补进去或手跑
  `tuios integration install claude-code codex opencode kimi pi`（会改写 `$HOME` 下 5 个 harness
  的配置文件，需单独确认）。

## 0.13.3 复核（2026-11-18）

只核了 pi ghost 行这一条（本次升级的直接原因），其余功能面未重新审。

* **`tuios daemon upgrade` 是原地 re-exec**：daemon 进程的 pid 和 `ps -o lstart` 都不变
  （本机仍是 11-16 09:42 启动的那个 pid），`/proc/<pid>/exe` 也仍指向安装路径而不是
  `(deleted)`。所以「我升级了吗」不能看进程启动时间，要看 `tuios list-verbs` 首行的
  banner（现为 `daemon 0.13.3`）或直接看行为。
* **pi 退出后的 ghost 行已修**：PR #2169（插件式上报从调用者自身开始走 ancestry）进了
  v0.13.3。用 0.13.3 daemon 复验（**先禁用本仓库当时的兜底扩展**，确保测的是 daemon 本身）：
  - `/quit` 退出：2s 内 `agent_state` → `none`，`list-agents` 里该 pane 消失；
  - `kill -9` pi：同样 2s 内 `none`（0.13.2 时这条路完全不清，现在由 lapse 覆盖）；
  - 分离会话（`-s ai`，没有 client attach）里同样清。
  结论：`SIGKILL` / 崩溃 / 未捕获异常这些「来不及上报」的退出现在都能被 daemon 自己清掉，
  所以本仓库那个 `tuios-clear-on-exit.ts` 兜底扩展与 `setup.sh` 里的链接已删除。
* **升级前就存在的 ghost 行不会回溯自愈**：daemon 原地 re-exec 后不记得旧 claim 的
  `harness_pid`，`agent_state` 又是从 session 文件恢复的，所以升级那一刻还在的 ghost 会一直
  留到该 pane 里再跑一次 agent（新的 `session_start` 会带上正确 pid）或手动
  `tuios set-agent-state none`。本次升级后实测有几条 30 分钟～15 小时的残留行自己消失了，
  但也遇到过需要手动清的，判断口径以 `explain-agent-detect` 的 verdict 为准。
* **仍然按设计保留行的情况**（不是 bug，来自 `docs/AGENT_STATE.md` *Losing an agent*）：
  agent 跑在 pane 里嵌套的 tmux / zellij / herdr server 或容器里时，pane 的 foreground 不是
  shell，lapse 不触发，行会留到那个中间层退出。
