# Contributing

[English](CONTRIBUTING.md) · [Português (Brasil)](CONTRIBUTING.pt-BR.md)

A personal project, but with clear rules so it does not turn into a mess.

## Workflow

1. Create a branch from `main` (`feat/`, `fix/`, `docs/`).
2. Make small commits with a message in the format below.
3. Test **on a real Omarchy/Hyprland** before opening a PR: the plugin touches
   windows, the bar and the OpenBot app, so it cannot be validated by reading
   the QML alone.
4. Open a PR describing the behavior before and after.

## Commit messages

Conventional Commits, in English:

```
type(scope): summary in the imperative

Optional body explaining the why, not the what.
```

Types used: `feat`, `fix`, `docs`, `build`, `chore`, `refactor`.

## Test checklist

```bash
omarchy plugin validate ~/.config/omarchy/plugins/io.github.andrecards.openbot-dock
~/.config/omarchy/plugins/io.github.andrecards.openbot-dock/openbot-dock-ctl.sh status
omarchy restart shell
```

- The icon shows in the bar and changes color in the three modes (black, blur,
  transparent).
- The panel opens and the three buttons respond.
- The dock slides in when the pointer touches the right edge and retracts when
  it moves away.
- The dock stays visible when switching workspaces.

## Code style

- QML: follow the Omarchy Shell pattern (`qs.Ui`, `qs.Commons`), with no
  external dependencies.
- Shell: `set -uo pipefail`, `command -v` before using a binary, no `eval`.
- Interface text goes in `i18n/`, always in English and Portuguese. The widget
  follows the system language and falls back to English.
- No temporary files in the root: use `.scratchpad/`.
