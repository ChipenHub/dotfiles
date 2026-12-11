# Disable the startup greeting and direnv status messages.
set -g fish_greeting
set -gx DIRENV_LOG_FORMAT ""

# Added by trae-cli installer
fish_add_path /Users/bytedance/.local/bin

# Default terminal editor
set -gx EDITOR nvim
set -gx VISUAL nvim

# especiallly for emacs's compile-mode
function rt
    readtags $argv | awk -F '\t' '{
        line = $3
        sub(/;".*/, "", line)
        print $2 ":" line ":" $1
    }'
end

# codex default yolo
abbr -a codex 'codex --yolo'


# Use the local proxy only for Pi and its child processes.
# function pi
# set -lx HTTP_PROXY http://127.0.0.1:7897
# set -lx HTTPS_PROXY http://127.0.0.1:7897
# set -lx http_proxy http://127.0.0.1:7897
# set -lx https_proxy http://127.0.0.1:7897
# command pi $argv
# end

# command replacements
abbr -a cd 'z'
abbr -a find 'fd'

# project
abbr -a ii 'cd /Volumes/disk1/CapCut/iOS/CapCut/'
abbr -a i2 'cd /Volumes/disk1/CapCut/iOS2/CapCut/'
abbr -a aa 'cd /Volumes/disk1/CapCut/Android/'

abbr -a mb 'make build'
abbr -a mi 'make install'
abbr -a mr 'make run'

# uv
abbr -a ur 'uv run' 
abbr -a up 'uv pip'
abbr -a urp 'uv run python3'

# list
abbr -a s 'eza -l'
abbr -a ss 'eza -al'
abbr -a l 'eza'

# nvim
abbr -a b 'nvim'

function __execute_with_nvim_default
    commandline -f expand-abbr
    if string match -qr '^\s*nvim\s*$' -- (commandline)
        commandline --replace 'nvim .'
    end
    commandline -f execute
end
bind \r __execute_with_nvim_default

# tldr — read pages from local cache (offline, no network needed)
# pages extracted from tldr-pages.en.zip / tldr-pages.zh.zip under ~/.cache/tldr
set -Ux TLDR_PAGES_SOURCE_LOCATION "file:///home/Chipen/.cache/tldr/pages"

# clear
abbr -a c 'clear'

# Chinese manpage /// deprecated
abbr -a cman 'man -M /usr/local/share/man/zh_CN'

# remove
abbr -a rmf 'rm -rf'

# cp
abbr -a cp 'cp -r'

# rg
abbr -a r 'rg --vimgrep'

# git
abbr -a g 'git'
abbr -a gs 'git status'
abbr -a gl 'git log'
abbr -a gd 'git diff'
begin
    set -l i
    for i in (seq 1 9)
        abbr -a gd$i "git diff HEAD~$i"
        abbr -a gl$i "git log -$i -p"
    end
end
abbr -a gr 'git reset HEAD~1'
abbr -a gc 'git commit -m'
abbr -a ga 'git commit -am'
abbr --add --position anywhere -- --force --force-with-lease

function commit --description 'Commit staged changes with a DeepSeek-generated message'
    set -l repo_check (git rev-parse --is-inside-work-tree 2>&1)
    if test $status -ne 0
        printf '%s\n' $repo_check >&2
        return 1
    end

    git diff --cached --quiet --
    set -l diff_status $status
    if test $diff_status -eq 0
        echo 'Nothing staged; no commit created.'
        return 0
    else if test $diff_status -ne 1
        echo 'Failed to inspect staged changes.' >&2
        return $diff_status
    end

    set -l message (begin
        printf '%s\n' \
            'Write a Git commit message for the staged diff below. First line: <type>: <lowercase English description>, using the narrowest conventional commit type. Optionally add a blank line then a short body explaining what changed and why. Output plain text only: no Markdown, no quotes, no scope, no trailing period.' \
            '<staged_diff>'
        git diff --cached --
        printf '%s\n' '</staged_diff>'
    end | pi \
        --model deepseek/deepseek-flash \
        --thinking off \
        --no-session \
        --no-tools \
        --no-extensions \
        --no-skills \
        --no-prompt-templates \
        --no-context-files \
        -p)
    set -l pi_status $status
    if test $pi_status -ne 0
        echo 'Failed to generate a commit message.' >&2
        return $pi_status
    end

    # Keep the multi-line message as one value, not a list of lines.
    set -l message (string trim -- $message | string join \n | string collect)
    if test -z "$message"
        echo 'DeepSeek returned an empty commit message; no commit created.' >&2
        return 1
    end

    set -l subject (string split -m1 \n -- $message)[1]
    if not string match -rq '^(build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test): [a-z0-9]' -- "$subject"
        printf 'DeepSeek returned an invalid commit message: %s\n' "$subject" >&2
        return 1
    end

    printf 'Commit message:\n%s\n' "$message"
    git commit -m "$message"
end

# find
abbr -a f 'find'

fish_add_path /opt/homebrew/bin

# pnpm
set -gx PNPM_HOME "/Users/bytedance/Library/pnpm"
if not string match -q -- $PNPM_HOME $PATH
  set -gx PATH "$PNPM_HOME" $PATH
end
# pnpm end

# add home path
fish_add_path $HOME/.local/bin

# ctags
abbr -a ct 'bash ~/scripts/gen_tags.sh'

# z
zoxide init fish | source

# nnn
export NNN_TRASH="trash"
set -gx NNN_OPENER "$HOME/.config/nnn/opener"
abbr -a n "nnn -ecA"

# Use the concrete NVM default without loading NVM during shell startup.
set -gx NVM_DIR "$HOME/.nvm"
if test -s "$NVM_DIR/alias/default"
  set -l nvm_default (string trim < "$NVM_DIR/alias/default")
  set -l nvm_bin "$NVM_DIR/versions/node/v$nvm_default/bin"
  if test -d "$nvm_bin"
    fish_add_path --prepend "$nvm_bin"
  end
end

function fish_prompt
    echo -n (prompt_pwd) "> "
end


# tmux: kill all sessions
function kas
    tmux list-sessions | while read -l line
        tmux kill-session -t (echo $line | cut -d: -f1)
    end
end
abbr -a t 'tmux'

if status is-login
    if test -z "$DISPLAY" ; and test "$XDG_VTNR" = 1
            exec startx
    end
end

# Pi
fish_add_path "/home/Chipen/.pi/agent/bin"

set -l proxy_port
switch (uname -s)
    case Darwin
        # Added by Antigravity CLI installer
        set -gx PATH "/Users/chipenjiang/.local/bin" $PATH

        set proxy_port 7897
    case Linux
        set -gx PATH "/home/Chipen/.local/bin" $PATH

        set proxy_port 7890
    case '*'
        echo "Don't tell me you are using Windows..."
end

# Local proxy
if set -q proxy_port[1]
    abbr -a proxy "export http{,s}_proxy=http://127.0.0.1:$proxy_port"
end
abbr -a unproxy 'set -e http_proxy https_proxy'

function mihomo-tun --description 'Toggle Mihomo TUN mode and restart the user service'
    set -l config "$HOME/.config/mihomo/config.yaml"
    set -l tmp (mktemp -- "$config.XXXXXX"); or return 1

    set -l changed_lines (MIHOMO_TUN_TMP="$tmp" perl -0777 -ne '
        my @tun = /^tun:[ \t]*(?:#[^\r\n]*)?\r?\n((?:[ \t].*\n?|\r?\n|\#.*\n?)*)/mg;
        unless (@tun == 1 && $tun[0] =~ /^( +)[^ \t#\r\n]/m) {
            die "Expected one top-level tun block\n";
        }
        my $indent = $1;
        my $block = $tun[0];
        my $enable_line;
        my $count = $block =~ s/^(\Q$indent\Eenable:[ \t]*)(true|false)([ \t]*(?:#[^\r\n]*)?)(?=\r?$)/$enable_line = $1 . ($2 eq "true" ? "false" : "true") . $3/meg;
        die "Expected one tun.enable boolean\n" unless $count == 1;
        s/(^tun:[^\n]*\n)\Q$tun[0]\E/$1$block/m or die "Could not replace tun block\n";
        my $header = $1;
        $header =~ s/\r?\n$//;
        open my $out, ">", $ENV{MIHOMO_TUN_TMP} or die "Could not open temporary config: $!\n";
        print {$out} $_ or die "Could not write updated config: $!\n";
        close $out or die "Could not close updated config: $!\n";
        print "$header\n$enable_line\n";
    ' < "$config")
    if test $status -eq 0; and test -s "$tmp"; and chmod --reference="$config" -- "$tmp"; and mv -- "$tmp" "$config"
        printf '%s\n' $changed_lines
        command systemctl --user restart mihomo
    else
        rm -- "$tmp"
        return 1
    end
end

# pi
abbr -a pi "http_proxy=http://127.0.0.1:$proxy_port https_proxy=http://127.0.0.1:$proxy_port pi"
