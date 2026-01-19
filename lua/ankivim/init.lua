-- ankivim.lua - Main plugin file
-- Place in: ~/.config/nvim/lua/ankivim/init.lua

local M = {}

-- Plugin state
M.config = {
  data_dir = vim.fn.stdpath('data') .. '/ankivim',
  deck_file = 'deck.txt',
}

M.current_card = nil
M.cards = {}
M.due_cards = {}

-- Initialize plugin
function M.setup(opts)
  M.config = vim.tbl_extend('force', M.config, opts or {})
  
  -- Create data directory if it doesn't exist
  vim.fn.mkdir(M.config.data_dir, 'p')
  
  -- Create commands
  vim.api.nvim_create_user_command('AnkiEdit', M.edit_deck, {})
  vim.api.nvim_create_user_command('AnkiStudy', M.study, {})
  vim.api.nvim_create_user_command('AnkiStats', M.show_stats, {})
  vim.api.nvim_create_user_command('AnkiAdd', M.add_card, {})
  vim.api.nvim_create_user_command('AnkiReset', M.reset_deck, {})
  vim.api.nvim_create_user_command('AnkiImport', M.import_cards, { range = true })
end

-- Parse deck file
function M.parse_deck()
  local deck_path = M.config.data_dir .. '/' .. M.config.deck_file
  local file = io.open(deck_path, 'r')
  
  if not file then
    return {}
  end
  
  local cards = {}
  local current_card = nil
  
  for line in file:lines() do
    if line:match('^Q:%s*(.+)') then
      if current_card then
        table.insert(cards, current_card)
      end
      current_card = {
        question = line:match('^Q:%s*(.+)'),
        answer = '',
        interval = 0,
        ease = 2.5,
        due = os.time(),
        reviews = 0,
      }
    elseif line:match('^A:%s*(.+)') and current_card then
      current_card.answer = line:match('^A:%s*(.+)')
    elseif line:match('^I:%s*(%d+)') and current_card then
      current_card.interval = tonumber(line:match('^I:%s*(%d+)'))
    elseif line:match('^E:%s*([%d%.]+)') and current_card then
      current_card.ease = tonumber(line:match('^E:%s*([%d%.]+)'))
    elseif line:match('^D:%s*(%d+)') and current_card then
      current_card.due = tonumber(line:match('^D:%s*(%d+)'))
    elseif line:match('^R:%s*(%d+)') and current_card then
      current_card.reviews = tonumber(line:match('^R:%s*(%d+)'))
    elseif line == '---' and current_card then
      table.insert(cards, current_card)
      current_card = nil
    end
  end
  
  if current_card then
    table.insert(cards, current_card)
  end
  
  file:close()
  return cards
end

-- Save deck file
function M.save_deck()
  local deck_path = M.config.data_dir .. '/' .. M.config.deck_file
  local file = io.open(deck_path, 'w')
  
  if not file then
    vim.notify('Failed to save deck', vim.log.levels.ERROR)
    return
  end
  
  for _, card in ipairs(M.cards) do
    file:write('Q: ' .. card.question .. '\n')
    file:write('A: ' .. card.answer .. '\n')
    file:write('I: ' .. card.interval .. '\n')
    file:write('E: ' .. card.ease .. '\n')
    file:write('D: ' .. card.due .. '\n')
    file:write('R: ' .. card.reviews .. '\n')
    file:write('---\n')
  end
  
  file:close()
end

-- Edit deck file
function M.edit_deck()
  local deck_path = M.config.data_dir .. '/' .. M.config.deck_file
  
  -- Create sample deck if it doesn't exist
  if vim.fn.filereadable(deck_path) == 0 then
    local file = io.open(deck_path, 'w')
    file:write('Q: What is the capital of France?\n')
    file:write('A: Paris\n')
    file:write('I: 0\n')
    file:write('E: 2.5\n')
    file:write('D: ' .. os.time() .. '\n')
    file:write('R: 0\n')
    file:write('---\n')
    file:write('Q: What is 2 + 2?\n')
    file:write('A: 4\n')
    file:write('I: 0\n')
    file:write('E: 2.5\n')
    file:write('D: ' .. os.time() .. '\n')
    file:write('R: 0\n')
    file:write('---\n')
    file:close()
  end
  
  vim.cmd('edit ' .. deck_path)
end

-- Add a new card interactively
function M.add_card()
  vim.ui.input({ prompt = 'Question: ' }, function(question)
    if not question or question == '' then return end
    
    vim.ui.input({ prompt = 'Answer: ' }, function(answer)
      if not answer or answer == '' then return end
      
      M.cards = M.parse_deck()
      table.insert(M.cards, {
        question = question,
        answer = answer,
        interval = 0,
        ease = 2.5,
        due = os.time(),
        reviews = 0,
      })
      M.save_deck()
      vim.notify('Card added successfully!', vim.log.levels.INFO)
    end)
  end)
end

-- SM-2 algorithm for spaced repetition
function M.calculate_next_interval(card, quality)
  -- quality: 0=again, 1=hard, 2=good, 3=easy
  
  if quality < 2 then
    card.interval = 1
    card.ease = math.max(1.3, card.ease - 0.2)
  else
    if card.reviews == 0 then
      card.interval = 1
    elseif card.reviews == 1 then
      card.interval = 6
    else
      card.interval = math.floor(card.interval * card.ease)
    end
    
    if quality == 3 then
      card.ease = card.ease + 0.15
      card.interval = math.floor(card.interval * 1.3)
    elseif quality == 2 then
      -- ease stays the same
    end
  end
  
  card.reviews = card.reviews + 1
  card.due = os.time() + (card.interval * 86400) -- convert days to seconds
  
  return card
end

-- Get due cards
function M.get_due_cards()
  M.cards = M.parse_deck()
  local due = {}
  local now = os.time()
  
  for _, card in ipairs(M.cards) do
    if card.due <= now then
      table.insert(due, card)
    end
  end
  
  return due
end

-- Study session
function M.study()
  M.due_cards = M.get_due_cards()
  
  if #M.due_cards == 0 then
    vim.notify('No cards due for review!', vim.log.levels.INFO)
    return
  end
  
  M.current_card = table.remove(M.due_cards, 1)
  M.show_question()
end

-- Show question
function M.show_question()
  if not M.current_card then
    vim.notify('Study session complete!', vim.log.levels.INFO)
    return
  end
  
  local buf = vim.api.nvim_create_buf(false, true)
  local width = 80
  local height = 20
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)
  
  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    row = row,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' AnkiVim - ' .. (#M.due_cards + 1) .. ' cards remaining ',
    title_pos = 'center',
  })
  
  local lines = {
    '',
    'Question:',
    '─────────',
    '',
    M.current_card.question,
    '',
    '',
    '─────────',
    '',
    'Press SPACE to reveal answer',
    'Press q to quit',
  }
  
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, 'modifiable', false)
  
  -- Keymaps
  vim.api.nvim_buf_set_keymap(buf, 'n', '<Space>', '', {
    callback = function()
      vim.api.nvim_win_close(win, true)
      M.show_answer()
    end,
    noremap = true,
    silent = true,
  })
  
  vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
    callback = function()
      vim.api.nvim_win_close(win, true)
      M.current_card = nil
    end,
    noremap = true,
    silent = true,
  })
end

-- Show answer
function M.show_answer()
  if not M.current_card then return end
  
  local buf = vim.api.nvim_create_buf(false, true)
  local width = 80
  local height = 25
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)
  
  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    row = row,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' AnkiVim - Answer ',
    title_pos = 'center',
  })
  
  local lines = {
    '',
    'Question:',
    '─────────',
    '',
    M.current_card.question,
    '',
    '',
    'Answer:',
    '─────────',
    '',
    M.current_card.answer,
    '',
    '',
    '─────────',
    '',
    'How well did you know this?',
    '',
    '  1 - Again (review soon)',
    '  2 - Hard (shorter interval)',
    '  3 - Good (normal interval)',
    '  4 - Easy (longer interval)',
    '',
    'Press q to quit',
  }
  
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, 'modifiable', false)
  
  -- Keymaps for rating
  for i = 1, 4 do
    vim.api.nvim_buf_set_keymap(buf, 'n', tostring(i), '', {
      callback = function()
        M.rate_card(i - 1)
        vim.api.nvim_win_close(win, true)
        
        if #M.due_cards > 0 then
          M.current_card = table.remove(M.due_cards, 1)
          M.show_question()
        else
          M.current_card = nil
          vim.notify('Study session complete!', vim.log.levels.INFO)
        end
      end,
      noremap = true,
      silent = true,
    })
  end
  
  vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
    callback = function()
      vim.api.nvim_win_close(win, true)
      M.current_card = nil
    end,
    noremap = true,
    silent = true,
  })
end

-- Rate the current card
function M.rate_card(quality)
  M.calculate_next_interval(M.current_card, quality)
  
  -- Update the card in the main cards list
  for i, card in ipairs(M.cards) do
    if card.question == M.current_card.question then
      M.cards[i] = M.current_card
      break
    end
  end
  
  M.save_deck()
end

-- Load or create session log
function M.load_session_log()
  local log_path = M.config.data_dir .. '/session_log.txt'
  local file = io.open(log_path, 'r')
  
  if not file then
    return {}
  end
  
  local sessions = {}
  for line in file:lines() do
    local date, cards_studied, correct, incorrect = line:match('(%d+)|(%d+)|(%d+)|(%d+)')
    if date then
      table.insert(sessions, {
        date = tonumber(date),
        cards_studied = tonumber(cards_studied),
        correct = tonumber(correct),
        incorrect = tonumber(incorrect),
      })
    end
  end
  
  file:close()
  return sessions
end

-- Save session log
function M.save_session_log(sessions)
  local log_path = M.config.data_dir .. '/session_log.txt'
  local file = io.open(log_path, 'w')
  
  if not file then
    return
  end
  
  for _, session in ipairs(sessions) do
    file:write(string.format('%d|%d|%d|%d\n',
      session.date,
      session.cards_studied,
      session.correct,
      session.incorrect
    ))
  end
  
  file:close()
end

-- Track session stats
M.session_stats = {
  cards_studied = 0,
  correct = 0,
  incorrect = 0,
}

-- Modified rate_card to track stats
function M.rate_card(quality)
  M.calculate_next_interval(M.current_card, quality)
  
  -- Track session stats
  M.session_stats.cards_studied = M.session_stats.cards_studied + 1
  if quality >= 2 then
    M.session_stats.correct = M.session_stats.correct + 1
  else
    M.session_stats.incorrect = M.session_stats.incorrect + 1
  end
  
  -- Update the card in the main cards list
  for i, card in ipairs(M.cards) do
    if card.question == M.current_card.question then
      M.cards[i] = M.current_card
      break
    end
  end
  
  M.save_deck()
  
  -- Save session if this was the last card
  if #M.due_cards == 0 then
    M.save_session_stats()
  end
end

-- Save session statistics
function M.save_session_stats()
  if M.session_stats.cards_studied == 0 then
    return
  end
  
  local sessions = M.load_session_log()
  local today = os.time() - (os.time() % 86400) -- Start of today
  
  -- Check if we already have an entry for today
  local found = false
  for i, session in ipairs(sessions) do
    if session.date == today then
      session.cards_studied = session.cards_studied + M.session_stats.cards_studied
      session.correct = session.correct + M.session_stats.correct
      session.incorrect = session.incorrect + M.session_stats.incorrect
      found = true
      break
    end
  end
  
  if not found then
    table.insert(sessions, {
      date = today,
      cards_studied = M.session_stats.cards_studied,
      correct = M.session_stats.correct,
      incorrect = M.session_stats.incorrect,
    })
  end
  
  M.save_session_log(sessions)
  
  -- Reset session stats
  M.session_stats = {
    cards_studied = 0,
    correct = 0,
    incorrect = 0,
  }
end

-- Create a simple bar chart
function M.create_bar_chart(values, labels, width, max_val)
  local lines = {}
  
  for i, val in ipairs(values) do
    local bar_width = math.floor((val / max_val) * width)
    local bar = string.rep('█', bar_width)
    local label = labels[i] or ''
    table.insert(lines, string.format('%-12s %s %d', label, bar, val))
  end
  
  return lines
end

-- Create a timeline chart
function M.create_timeline(sessions, days)
  local lines = {}
  local now = os.time()
  local day_seconds = 86400
  
  -- Get data for last N days
  local timeline_data = {}
  for i = days - 1, 0, -1 do
    local day_start = now - (i * day_seconds)
    day_start = day_start - (day_start % day_seconds)
    
    local found = false
    for _, session in ipairs(sessions) do
      if session.date == day_start then
        timeline_data[days - i] = session.cards_studied
        found = true
        break
      end
    end
    
    if not found then
      timeline_data[days - i] = 0
    end
  end
  
  -- Find max value for scaling
  local max_val = 0
  for _, val in ipairs(timeline_data) do
    if val > max_val then
      max_val = val
    end
  end
  
  if max_val == 0 then
    max_val = 1
  end
  
  -- Create chart (height of 10)
  local height = 10
  for row = height, 1, -1 do
    local line = string.format('%2d │', math.floor((row / height) * max_val))
    
    for _, val in ipairs(timeline_data) do
      local bar_height = math.floor((val / max_val) * height)
      if bar_height >= row then
        line = line .. '██'
      else
        line = line .. '  '
      end
    end
    
    table.insert(lines, line)
  end
  
  -- Add x-axis
  local axis = '   └' .. string.rep('──', days)
  table.insert(lines, axis)
  
  -- Add day labels
  local labels = '     '
  for i = 1, days do
    if i % 5 == 1 or i == days then
      labels = labels .. string.format('%-2d', days - i)
    else
      labels = labels .. '  '
    end
  end
  table.insert(lines, labels .. ' days ago')
  
  return lines
end

-- Show statistics with graphs
function M.show_stats()
  M.cards = M.parse_deck()
  local total = #M.cards
  local due = #M.get_due_cards()
  
  local new_cards = 0
  local learning = 0
  local review = 0
  
  for _, card in ipairs(M.cards) do
    if card.reviews == 0 then
      new_cards = new_cards + 1
    elseif card.interval < 21 then
      learning = learning + 1
    else
      review = review + 1
    end
  end
  
  -- Load session history
  local sessions = M.load_session_log()
  
  -- Calculate total stats
  local total_studied = 0
  local total_correct = 0
  local total_incorrect = 0
  
  for _, session in ipairs(sessions) do
    total_studied = total_studied + session.cards_studied
    total_correct = total_correct + session.correct
    total_incorrect = total_incorrect + session.incorrect
  end
  
  local accuracy = 0
  if total_studied > 0 then
    accuracy = math.floor((total_correct / total_studied) * 100)
  end
  
  -- Create stats window
  local buf = vim.api.nvim_create_buf(false, true)
  local width = 80
  local height = 40
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)
  
  local win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    row = row,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' AnkiVim Statistics ',
    title_pos = 'center',
  })
  
  local lines = {
    '',
    '═══════════════════════════════════════════════════════════════════════════',
    '  DECK OVERVIEW',
    '═══════════════════════════════════════════════════════════════════════════',
    '',
    string.format('  Total Cards:     %d', total),
    string.format('  Due Today:       %d', due),
    '',
  }
  
  -- Card type distribution
  vim.list_extend(lines, {'  Card Distribution:', ''})
  local max_cards = math.max(new_cards, learning, review, 1)
  local bar_lines = M.create_bar_chart(
    {new_cards, learning, review},
    {'New', 'Learning', 'Review'},
    40,
    max_cards
  )
  for _, line in ipairs(bar_lines) do
    table.insert(lines, '  ' .. line)
  end
  
  vim.list_extend(lines, {
    '',
    '═══════════════════════════════════════════════════════════════════════════',
    '  STUDY HISTORY',
    '═══════════════════════════════════════════════════════════════════════════',
    '',
    string.format('  Total Studied:   %d cards', total_studied),
    string.format('  Accuracy:        %d%%', accuracy),
    string.format('  Correct:         %d', total_correct),
    string.format('  Incorrect:       %d', total_incorrect),
    '',
  })
  
  -- Timeline chart
  if #sessions > 0 then
    vim.list_extend(lines, {'  Cards Studied (Last 30 Days):', ''})
    local timeline = M.create_timeline(sessions, 30)
    for _, line in ipairs(timeline) do
      table.insert(lines, '  ' .. line)
    end
  else
    table.insert(lines, '  No study history yet. Start studying to see your progress!')
  end
  
  vim.list_extend(lines, {
    '',
    '═══════════════════════════════════════════════════════════════════════════',
    '',
    '  Press q to close',
    '',
  })
  
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, 'modifiable', false)
  
  -- Add syntax highlighting
  vim.api.nvim_buf_set_option(buf, 'filetype', 'ankivim-stats')
  
  -- Keymaps
  vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
    callback = function()
      vim.api.nvim_win_close(win, true)
    end,
    noremap = true,
    silent = true,
  })
  
  vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
    callback = function()
      vim.api.nvim_win_close(win, true)
    end,
    noremap = true,
    silent = true,
  })
end

function M.reset_deck()
  local choice = vim.fn.confirm("Reset ALL learning progress? This cannot be undone.", "&Yes\n&No", 2)
  if choice ~= 1 then return end

  M.cards = M.parse_deck()
  local count = 0
  
  for _, card in ipairs(M.cards) do
    card.interval = 0
    card.ease = 2.5
    card.reviews = 0
    card.due = os.time() -- Make them due immediately
    count = count + 1
  end
  
  M.save_deck()
  vim.notify("Reset learning state for " .. count .. " cards.", vim.log.levels.INFO)
end

-- Import cards from current buffer
-- Format per line: Question text ;; Answer text
function M.import_cards(opts)
  -- Get the range of lines (visual selection or whole file if no selection)
  local start_line = opts.line1 - 1
  local end_line = opts.line2
  local lines = vim.api.nvim_buf_get_lines(0, start_line, end_line, false)
  
  M.cards = M.parse_deck()
  local count = 0
  
  for _, line in ipairs(lines) do
    -- We use ;; as a separator between Question and Answer
    local question, answer = line:match("^(.-)%s*;;%s*(.+)$")
    
    if question and answer and question ~= "" and answer ~= "" then
      table.insert(M.cards, {
        question = question,
        answer = answer,
        interval = 0,
        ease = 2.5,
        due = os.time(),
        reviews = 0,
      })
      count = count + 1
    end
  end
  
  if count > 0 then
    M.save_deck()
    vim.notify("Successfully imported " .. count .. " new cards!", vim.log.levels.INFO)
  else
    vim.notify("No valid cards found. Use format: Question ;; Answer", vim.log.levels.WARN)
  end
end

return M
