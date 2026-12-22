# drills.nvim

Editing drills inside Neovim, mostly for the native multicursor of Neovim 0.13+.
Pick a drill, edit the text until it matches the goal, check it off.

27 drills, ordered from the most common use case to the least: renaming some or all
matches, commenting out lines, turning a list of URLs into Markdown, adding JSON tags
to a Go struct, CSV to JSON and so on. Each one comes with the keys to press, why that
way of placing cursors fits, and for some a faster way without cursors.

## Requirements

- Neovim 0.13+ for the multicursor drills. On older versions you can still open, edit
  and check every drill, just without extra cursors.
- No other plugins.

## Install

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "LintaoAmons/drills.nvim",
  cmd = { "Drill", "DrillCheck", "DrillReset" },
}
```

No `setup()` is needed. With another plugin manager, add the repository to your
runtimepath; the commands are defined in `plugin/drills.lua`.

Try it without touching your config:

```bash
git clone https://github.com/LintaoAmons/drills.nvim /tmp/drills.nvim
nvim --clean --cmd 'set rtp^=/tmp/drills.nvim' -c Drill
```

## Usage

| Command | What it does |
|---|---|
| `:Drill` | Pick a drill; finished ones show `[x]` |
| `:DrillCheck` | Check your text; points to the lines that differ. Some drills then show a faster way without extra cursors |
| `:DrillReset` | Restore the starting text; keeps the finished mark |

`:Drill` opens a new tab: the drill buffer on the left, the goal and hints on the right.
Edit the left side, run `:DrillCheck`, and when it passes the drill is marked done.

- The drill buffer has no file, so `:w` and autosave plugins cannot write anything.
- Finished drills are stored in `stdpath("state")/drills.json` (only the drill id and
  the date, never your text).
- In the drill buffer `f`, `t`, `;`, `,` are plain Vim and mini.pairs is off, so the hints
  work whatever your config maps to those keys.

## Keys in the drill buffer

These keys are set only in the drill buffer (Neovim 0.13+); your own mappings elsewhere
are untouched. `Option` is `Alt`/`Meta`; your terminal must send it as Meta.

| Key | Action |
|---|---|
| `<M-d>` | Add a cursor, then jump to the next match of the word |
| `<M-L>` (Option-Shift-l) | A cursor on every match of the word |
| `<M-Up>`, `<M-Down>` | Add a cursor, then move up or down |
| `<M-LeftMouse>` | Toggle a cursor where you click |
| `<M-LeftDrag>` | A cursor on each dragged line, same column |
| `<Esc>` | Back to one cursor |

Neovim's own keys work too, for example `V` then `Q` for a cursor on every selected line,
or `/text`, `Enter`, `zqn` for every match of a search. See `:h mcursor`.

## Which way to add cursors

| The places you want | Use |
|---|---|
| Some matches of a word | `<M-d>`, one at a time |
| Every match of a word | `<M-L>` |
| A few lines above or below | `<M-Up>`, `<M-Down>` |
| Every line in a block | `V`, select, `Q` |
| Every match of a search | `/text`, `Enter`, `zqn` |
| Scattered, no pattern | `Option`-click |
| Same screen column on several lines | `Option`-drag |
| The same simple change on every match or line | no cursors: `:s` or `:norm` |

If you use flash.nvim, its `f`/`t` only know the main cursor; map them back to Neovim's
own keys while there are several cursors.

## Add a drill

Edit `lua/drills/problems.lua`; the format is described at the top of that file. Put the
drill where its use case belongs in the order, and never change an existing `id`:
finished drills are recorded by id.

## Tests

The tests start another Neovim and really press each drill's hinted keys, then check the
result. For mouse steps they send the click and drag events a terminal would send; a
physical mouse is not tested.

```bash
nvim -l test/run.lua                      # this nvim, clean environment
nvim -l test/run.lua /path/to/nvim clean  # another nvim binary
nvim -l test/run.lua nvim config          # with your own config loaded
```

## License

MIT
