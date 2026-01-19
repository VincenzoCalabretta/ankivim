# AnkiVim.nvim

A simple Anki-style spaced repetition flashcard system for Neovim.

## Features

- 📚 Simple text-based flashcard format
- 🧠 SM-2 spaced repetition algorithm
- 🎯 4 difficulty ratings (Again, Hard, Good, Easy)
- 📊 Progress statistics
- 💾 Auto-save after each review

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)
```lua
return {
  'v/ankivim.nvim',
  url = 'ssh://git@10.10.0.101/v/ankivim.git',
  config = function()
    require('ankivim').setup({
      data_dir = vim.fn.stdpath('data') .. '/ankivim',
      deck_file = 'deck.txt',
    })
    
    -- Keybindings
    vim.keymap.set('n', '<leader>as', '<cmd>AnkiStudy<cr>', { desc = 'Anki Study' })
    vim.keymap.set('n', '<leader>aa', '<cmd>AnkiAdd<cr>', { desc = 'Anki Add Card' })
    vim.keymap.set('n', '<leader>ae', '<cmd>AnkiEdit<cr>', { desc = 'Anki Edit Deck' })
    vim.keymap.set('n', '<leader>at', '<cmd>AnkiStats<cr>', { desc = 'Anki Stats' })
  end,
}
```

## Usage

### Commands

- `:AnkiEdit` - Edit your deck file
- `:AnkiAdd` - Add a new card interactively
- `:AnkiStudy` - Start a study session
- `:AnkiStats` - View statistics
- `:AnkiReset` - Reset learning state of the deck
- `:AnkiImport` - Bulk import of questions from a file

During Study Session:
```
SPACE - Reveal answer (when viewing question)
1 - Again (review soon)
2 - Hard (shorter interval)
3 - Good (normal interval)
4 - Easy (longer interval)
q - Quit session
ESC - Close stats window
```

### Flashcard Format

Cards are stored in a simple text format:

```
- **Q:** Question
- **A:** Answer
- **I:** Interval (days)
- **E:** Ease factor
- **D:** Due date (Unix timestamp)
- **R:** Review count
---
Q: what is your name?
A: v
I: 1
E: 2.3
D: 1768863759
R: 1
---

```

### Bulk importing questions
Type your questions using ;; to separate the question from the answer. Example:

```
What is the capital of Spain? ;; Madrid
What does HTML stand for? ;; HyperText Markup Language
Lua array indices start at? ;; 1
```
