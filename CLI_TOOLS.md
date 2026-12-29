# 常用 CLI 工具速览

本文件是日常终端环境里值得优先使用的工具清单。
末尾附一些零散但仍常用的命令片段。

## 搜索 / 过滤 / 选择

rg (ripgrep)：递归搜索文件内容，通常替代 grep / ack / ag；遵守 .gitignore，速度快。
fd：更现代的 find，默认忽略 .gitignore，常和 fzf 搭配选择文件。
fzf：交互式模糊查找器；^T 选文件、Alt-C 跳目录、`**` 补全、进程/会话选择；历史搜索 ^R 归 atuin。
peco：交互式过滤器；功能和 fzf 有重叠，现阶段优先用 fzf。
choose：按列/字段抽取文本，比 cut 更直观。
sd：更友好的 sed 替代品，适合简单文本替换。
ast-grep (sg)：基于 AST 的结构化代码搜索/替换工具，比纯文本 grep/sed 更适合跨语言重构。
jq：JSON 查询、过滤、格式化工具，查看 REST API 输出必备。
yq：YAML/TOML/XML 结构化查询工具，jq 思路的配置文件处理器。

## 文件查看 / 目录导航 / 文件管理

eza：现代 ls 替代品；本 repo 已将 ls/ll/la 等 alias 到 eza（可用时）。
bat：带语法高亮和 git diff 标记的 cat/less 替代品，也常作 fzf preview。
yazi：终端文件管理器，适合快速浏览、预览和批量文件操作。
zoxide：更聪明的 cd，根据访问频率跳转目录；常用 `z <目录片段>`。
broot：交互式目录树/文件浏览器，适合在大目录中快速定位。
tree：传统目录树输出，适合脚本或文档展示。
lnav：交互式日志查看器，支持多日志合并、过滤和 SQL 查询。
multitail：同时 tail 多个日志；低频，简单场景可用 `tail -f` + tmux/zellij 分屏。
hexyl：彩色十六进制查看器，替代 xxd/hexdump 的阅读场景。
ouch：统一压缩/解压入口，减少记 tar/zip/7z 参数。
csvlens：几十 GB CSV 都能浏览。
mcat/mdcat/flint/leaf/glow：终端 Markdown 阅读器，适合快速预览 README/笔记。
bookokrat：终端 EPUB/PDF 阅读器，可把 EPUB 拆成 markdown 章节供下游工具使用。
jdupes：快速重复文件查找，支持硬链接或删除清理，比 fdupes 快。
unison：双向文件同步工具，适合两台机器/目录间保持一致；单向同步仍可用 rsync。

## 磁盘 / 进程 / 系统监控

dust：更直观的 du，可视化展示目录体积。
ncdu：交互式磁盘占用分析，适合清理大目录。
duf：更好看的 df，展示磁盘/挂载点使用情况。
dua-cli：快速扫描目录、找出占用空间最大的文件和文件夹，并提供交互式终端界面来帮助清理磁盘。
procs：现代 ps 替代品，输出更易读。
bottom (btm)：现代 top/htop 替代品，CPU/内存/磁盘/网络/进程一屏查看。
btop：另一个漂亮的系统监控工具；和 bottom 类似，按机器可用性选择。
glances：跨平台系统监控，可远程/网页模式；Python 环境中可用。
htop：经典交互式 top 替代品，远程机器上仍常见。
cpulimit：限制进程 CPU 占用，临时压住发热/高负载进程。
pstree：用树形结构查看进程父子关系。
vnstat：基于内核计数的网络流量统计，按网卡记录日/月用量，不抓包、开销极低。
fastfetch：快速输出系统/硬件/终端环境概览，替代 neofetch 类工具。

## Git / 版本控制 / Diff

jj (Jujutsu)：Git 兼容的新一代 VCS；本 dotfiles 仓库提交/推送优先用 jj。
lazygit：交互式 Git TUI，适合查看状态、提交、rebase、stash。
gitui：Rust 写的 Git TUI，lazygit 的轻量替代选择。
tig：经典字符界面 Git 浏览器，适合查看 log/blame/status。
delta：漂亮的 git diff pager，支持 side-by-side、行号、语法高亮。
icdiff：并排 diff；delta 不可用时仍可作为 git diff viewer。
gh：GitHub 官方 CLI，管理 PR/issue/release/workflow，常见仓库操作不用开浏览器。
difft (difftastic)：基于 AST 的结构化 diff，比行级 diff 更懂代码语义，可配置为 git diff 工具。

## Shell / 提示符 / 历史 / 环境管理

starship：跨 shell prompt，启动快、可配置，zsh/bash/fish 都能用。
atuin：Shell 历史数据库和同步工具，增强 Ctrl-R 搜索。
carapace：补全多路复用器（carapace-bin）；为 ~800 个命令提供统一补全，接管 git/jj/brew/kubectl/tmux 等自带补全，也能桥接 bash/zsh/fish 补全脚本。本 repo 在 .zshrc/.bashrc 里以缓存方式加载，自建命令的补全放 ~/.config/carapace/specs/。
mise：多语言运行时/工具版本管理器；本环境默认用它管理 node/python/go。
direnv：进入目录时自动加载/卸载环境变量，适合项目级开发环境。
nvm：Node 版本管理器；本 repo 作为 mise 缺失时的 fallback，不再优先依赖。
topgrade：一键升级系统包、语言包、插件等；高影响操作，运行前确认范围。
thefuck：根据上一条失败命令给出修正建议；有趣但低频，按需启用。

## 终端复用 / 会话 / 远程

tuios：日常主力终端复用器，支持各种AI agnet
zellij：终端复用器，替代多数本地 tmux 使用场景。
herdr：多 agent / 多 pane 协作时的终端编排工具，本环境常与 zellij 搭配。
tmux：经典终端复用器；本 repo 保留用于远程 SSH 兼容场景。
tmuxinator：tmux 会话项目模板管理器，适合一键启动固定布局。
xpanes：基于 tmux 的同步分屏/批量 SSH 工具。
fzsession：本 repo 自带脚本，用 fzf 在 zellij + tmux session 间选择附加。
mosh：基于 UDP 的远程终端连接，弱网/漫游 IP 下比 ssh 更稳。
scp -O：本 repo alias 保留旧 scp 协议，兼容不支持 SFTP scp 的远端。

## 下载 / 网络 / 媒体 / 文档转换

curl：通用 HTTP/API 调试和下载工具，脚本里最常见。
wget：传统下载工具，递归下载和镜像站点时仍方便。
aria2c：多源/多线程下载器，适合大文件和断点续传。
axel：简单多线程下载器；现在多数场景可用 aria2c/curl/wget 替代。
xh：Rust 写的 HTTPie 风格客户端，适合人类可读的 API 调试。
httpie (http)：人类友好的 HTTP 客户端；若已安装可替代复杂 curl 参数。
carbonyl：基于 Chromium 内核的终端浏览器
yt-dlp：主流媒体下载工具，优先替代 youtube-dl / you-get。
ffmpeg：音视频转码、抽帧、合并、录制的瑞士军刀。
pandoc：文档格式转换器，Markdown/HTML/LaTeX/Word/PDF 流转常用。
imagemagick：图片格式转换、裁切、压缩、批处理；命令通常是 `magick`。
graphviz：用 DOT 文本生成流程图/关系图。

## 开发 / 构建 / 统计 / 性能

cloc：统计代码行数、注释、空行和语言分布。
scc：Go 写的极快代码统计工具，cloc 的高速替代，附带复杂度估算。
hyperfine：命令行 benchmark 工具，比较不同命令/参数性能。
parallel：GNU parallel，并行执行命令；复杂批处理比 xargs -P 更强。
ctags / global / cscope：传统代码索引工具，老项目和 Vim 工作流中仍有价值。
cppman：C/C++ 手册查询工具；低频，按需 pip 安装。
bpython：增强 Python REPL；简单场景可用 python/ipython。
mycli：带补全和高亮的 MySQL 客户端。

## 本 repo / 个人命令

process_monitor.sh：本 repo 脚本，用 fzf 选择并查看/处理进程。
bin/update_all.sh：更新系统包、语言包、插件等；高风险，需明确确认后运行。
setup.sh：初始化/修复 dotfiles 链接与依赖；会写入 $HOME 和使用网络，需明确确认后运行。

## 命令片段

```sh
# ── fd ────────────────────────────────────────────────
fd -e md                          # 按后缀查找
fd -E examples '.go$'             # 排除目录后正则匹配
fd -e md --exec wc -l {}          # 对结果批量执行命令

# ── ffmpeg ────────────────────────────────────────────
ffmpeg -i in.mp4                  # 查看元数据（无输出文件即仅打印信息）
ffmpeg -i in.mp4 -ss 00:26:50 -t 02:28:02 -acodec copy -vcodec copy out.mp4   # 无损剪切
ffmpeg -i video.ext -i audio.ext -c:v copy -c:a copy out.ext                  # 合并音视频
for f in *.m4a; do ffmpeg -i "$f" -vn -b:a 320k "${f%.m4a}.mp3"; done         # 批量转 mp3
ffmpeg -r 18 -pattern_type glob -i '*.png' -s hd1080 -pix_fmt yuv420p out.ext # 图片序列转视频

# ── parallel ──────────────────────────────────────────
find . -name '*.html' | parallel gzip --best      # 批量压缩
cat big.log | parallel --pipe grep pattern        # 分块并行过滤（--pipe）
seq 50 | parallel -n0 -q curl 'example.com'       # 并发压测，核数即并发度

# ── xpanes ────────────────────────────────────────────
xpanes -c "ping {}" 192.168.0.{1..9}                          # 同步 ping 多主机
xpanes --log=~/log --ssh user1@host1 user2@host2              # 批量 SSH 并记录日志
docker ps -q | xpanes -c "docker exec -it {} sh"              # 对每个容器开一个 pane

# ── pandoc ────────────────────────────────────────────
pandoc -f docx -t markdown x.docx -o x.md --extract-media=.   # docx → markdown（导出图片）
```
