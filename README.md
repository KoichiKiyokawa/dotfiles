# dotfiles

Dotfiles for Apple Silicon macOS and Linux x86_64/arm64, managed with
[mise bootstrap](https://mise.jdx.dev/bootstrap.html).

- CLI tools and Node.js are declared in `mise/config.toml` under `[tools]`.
- Git, curl, native dependencies, and macOS apps use mise's built-in Homebrew managers.
- Configuration files link directly to this checkout with mise's `[dotfiles]`.
- zsh plugins use [sheldon](https://github.com/rossmacarthur/sheldon).

![terminal](https://github.com/user-attachments/assets/c2c655a1-d454-4831-b886-29e0d3f21630)

## Setup

The committed `bin/mise` script downloads the pinned mise release on first use. An
existing mise installation is not required. Git, Bash, curl, tar, and a SHA-256
checksum utility must be available before running it. On macOS, install Apple's
Command Line Tools first with `xcode-select --install`. On Linux, install zsh
with your distribution's package manager. Homebrew itself is optional: mise
installs Homebrew packages into `/opt/homebrew` on macOS or
`/home/linuxbrew/.linuxbrew` on Linux, including their runtime dependencies.
Source builds may need your distribution's compiler/build tools.

```sh
git clone https://github.com/KoichiKiyokawa/dotfiles.git ~/dotfiles
cd ~/dotfiles
./bin/mise trust ./mise/config.toml
MISE_GLOBAL_CONFIG_FILE="$PWD/mise/config.toml" ./bin/mise bootstrap --dry-run
MISE_GLOBAL_CONFIG_FILE="$PWD/mise/config.toml" ./bin/mise bootstrap
exec zsh
```

Keep the checkout at `~/dotfiles`, or make that path a symlink to the checkout.
The configuration sources use this path.
To make zsh your login shell, run `chsh -s "$(command -v zsh)"` separately.

Run `mise run codex:setup` to configure Codex and install pstack skills in
`~/.agents/skills/`. To install pstack alone, run `mise run codex:pstack`.

Put machine-specific shell settings in `zsh/local.zsh`.
Bootstrap creates this file if missing and preserves its contents.
On macOS, Flow requires an Apple Account signed into the App Store.
System configuration changes may require sudo.

## Updates and previews

```sh
cd ~/dotfiles
mise bootstrap --dry-run
mise bootstrap --update --upgrade
# Only macOS apps managed by brew-cask:
mise bootstrap packages upgrade --manager brew-cask
# Only configuration links, without packages or system tasks:
mise bootstrap --only dotfiles
```

CLI tools use `latest`; Node.js uses `lts`. `--upgrade` updates installed versions.
Plain `mise bootstrap` installs missing packages but does not upgrade installed apps.
Close self-updating apps before upgrading them. Run upgrades in an interactive
terminal so mise can prompt for sudo when required.

To update mise itself, replace `VERSION` with the desired release and run these
commands from the repository root.

```sh
./bin/mise generate install-script --version VERSION --write ./bin/mise
./bin/mise --version
```

### Tinycast

On macOS, `mise bootstrap` installs Tinycast and links
`~/.config/tinycast/settings.json` to [tinycast/settings.json](tinycast/settings.json).

1. If Vorssaint is installed, disable its launch at login and quit it to free
   the shortcuts.
1. Open Tinycast and grant Accessibility access for pasting and window actions.
1. In **Settings → General**, turn on **Launch at login**.
1. In **Settings → Backup → Settings File**, turn on **Sync settings file**
   and choose **Import**. Tinycast writes changes made in Settings to the linked
   file. [Tinycast settings file documentation](https://tinycast.dev/docs/reference/backup/#settings-file)
1. In **Settings → Commands → Custom Commands**, choose **Import Raycast Scripts**
   and select `~/dotfiles/tinycast/commands`. Tinycast stores the command in its
   local library. [Tinycast custom commands documentation](https://tinycast.dev/docs/launcher/commands/#custom-commands)

| Shortcut | Action |
| --- | --- |
| ⌥Space | Open Tinycast |
| ⌃⌘E | Open the emoji picker |
| ⌃⌘V | Open clipboard history |
| ⌃⌥Return | Maximize the active window |
| ⌃⌥← or ⌃⌥→ | Move the active window to the previous or next display |

To prevent sleep, open Tinycast, type `awake`, and select **Keep Awake**.
Enter `8h` for eight hours or `30m` or `30` for 30 minutes. Leave the field
blank for eight hours. Enter `status` to check the remaining time or `0` to
stop the timer.

Tinycast switches to the ABC input source while the launcher is open and restores
the previous input source when it closes.

### Battery charge limit

To extend battery lifespan, set the macOS Charge Limit to 80% manually:

1. Open System Settings.
1. Go to Battery.
1. Click the info button next to Charging.
1. Set Charge Limit to 80%.

This setting is applied manually and is not part of bootstrap.
