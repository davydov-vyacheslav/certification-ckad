# Vim for the Exam

> **Prerequisite topic. Do this first.** The exam ships `vim` (and `nano`), and you will edit YAML by hand for 2 hours. Vim pays for itself on Day 1.
>
> Tasks live in [practice.md](practice.md).

---

## Set up `~/.vimrc` first

Everything below assumes it. This config keeps YAML indentation from fighting you:
```vim
" ~/.vimrc — survival config for YAML
set expandtab          " spaces, not tabs (YAML hates tabs)
set tabstop=2
set shiftwidth=2
set autoindent
set number
" Press F2 to toggle paste mode when pasting blocks
set pastetoggle=<F2>
```

## Modes

Vim has no toolbar, only modes. `Esc` always returns to Normal.

| Mode | Used for | Enter with |
|---|---|---|
| Normal | moving, issuing commands | `Esc` |
| Insert | typing text | `i` `a` `I` `A` `o` `O` |
| Visual | selecting text | `v` `V` `Ctrl-v` |
| Command-line | search/replace, save/quit | `:` |

| Insert key | Effect |
|---|---|
| `i` / `a` | before / after the cursor |
| `I` / `A` | start / end of the line |
| `o` / `O` | new line below / above |

## Moving (Normal mode)

| Keys | Moves to |
|---|---|
| `h` `j` `k` `l` | left / down / up / right |
| `w` / `b` | next / previous word |
| `0` / `$` | start / end of line |
| `gg` / `G` | first / last line |
| `:N<Enter>` | line `N` |
| `%` | matching bracket |

## Editing

An operator plus a motion is one edit: `d` delete, `c` change (delete, then Insert), `y` yank (copy).

- `dw`, `d$`, `dd` (whole line), `cw` (change a word), `yy` (copy line).
- `p` pastes after, `P` before.
- A count works with any of them: `3dd`, `2yy`.
- `u` undo, `Ctrl-r` redo, `.` repeat the last change.

**Visual mode fixes indentation.** `V`, then `j` to grow the selection, then `>` or `<` shifts the block by one `shiftwidth` (2). Select the misindented block, shift it, done. `Ctrl-v` selects a column, which is handy for adding `-` to a run of list items.

## Search & replace

- `/pattern` forward, `?pattern` backward, `n` / `N` repeat.
- `:%s/old/new/g` replaces every match in the whole file. Without `g` it replaces only the first match per line. `:%s/old/new/gc` asks before each one.
- `:5,12s/old/new/g` limits it to lines 5–12.

## Save & quit

`:w` save · `:q` quit · `:wq` or `ZZ` save and quit · `:q!` quit without saving.

**Gotchas**
- **Paste trap:** with `autoindent`, pasting a multi-line YAML block makes indentation climb line after line. Press `F2` before pasting and again after. If it already happened, `u` and retry.
- YAML does not allow tabs, so `expandtab` is not optional.
- `dw` then `i` is slower than `cw`. `.` after the first fix is often faster than retyping it.

**Read:** [Vim documentation](https://vimhelp.org/) · [Vim cheat sheet (external, general reference)](https://vim.rtorr.com/)
