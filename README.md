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
{
  'yourusername/ankivim.nvim',
  config = function()
    require('ankivim').setup()
  end
}
```

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)
```lua
use {
  'yourusername/ankivim.nvim',
  config = function()
    require('ankivim').setup()
  end
}
```

## Usage

### Commands

- `:AnkiEdit` - Edit your deck file
- `:AnkiAdd` - Add a new card interactively
- `:AnkiStudy` - Start a study session
- `:AnkiStats` - View statistics

### Flashcard Format

Cards are stored in a simple text format:
