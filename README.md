# Omarada

An **Open Window 64** (Harada method) goal-chart widget for the Omarchy shell: one main goal, eight pillars, and sixty-four daily actions in a compact 9×9 grid that opens from the bar.

![Omarada preview](preview.png)

## Features

- Classic 9×9 Open Window 64 grid (center main goal, 8 surrounding pillars, 8 outer 3×3 action blocks).
- Hover any cell to focus it and read the full text in the detail bar below.
- Single-click a daily action to check/uncheck it for today; double-click any editable cell to edit inline.
- Full keyboard navigation (`Arrow` keys / `Tab`, `Enter` to toggle/edit, `Esc` to cancel or close).
- IPC support for toggling from keybindings or scripts (`omarchy-shell v1nd1c7.omarada toggle`).
- Local persistence in `~/.local/state/omarchy/omarada/chart.json` plus automatic Markdown export to `~/.local/state/omarchy/omarada/chart.md`.
- Follows Omarchy theme colors, fonts, and motion settings live.
- Live translations: English (`en`), Serbian (`sr`), and Croatian (`hr`).

## Requirements & Dependencies

- Omarchy shell (`omarchy-shell` / Quickshell) supporting plugin `schemaVersion: 1`.
- No external CLI tools, system packages, or network access required.
- Local state is stored under `~/.local/state/omarchy/omarada/`.

## Installation

```bash
omarchy plugin add https://github.com/v1nd1c7/omarchy-omarada.git --enable
```

Or add without enabling immediately and place it manually:

```bash
omarchy plugin add https://github.com/v1nd1c7/omarchy-omarada.git
omarchy plugin enable v1nd1c7.omarada --section right
```

## Usage

- Click the bar icon to open or close the Omarada panel.
- **Hover** over a cell to focus it and preview its full text in the detail bar.
- **Click** a daily action cell to check or uncheck it for today.
- **Click** the main goal, a pillar cell, or the detail bar preview text to edit (or **double-click** any cell to edit).
- **Press `Esc`** to cancel editing or close the panel.
- **IPC commands:**
  ```bash
  omarchy-shell v1nd1c7.omarada open
  omarchy-shell v1nd1c7.omarada close
  omarchy-shell v1nd1c7.omarada toggle
  ```

## Updating

```bash
omarchy plugin update v1nd1c7.omarada
```

## Removal

```bash
omarchy plugin remove v1nd1c7.omarada
```

Removing the plugin leaves your saved chart data intact in `~/.local/state/omarchy/omarada/`. Delete that directory manually if you also want to remove your saved goals and daily check history:

```bash
rm -rf ~/.local/state/omarchy/omarada
```

## License

[MIT](LICENSE)
