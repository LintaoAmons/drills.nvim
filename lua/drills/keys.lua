-- Keys set only in the drill buffer, so the user's own mappings are untouched.
-- Multicursor is native in Neovim 0.13+.
return function(buf)
  -- The hints need plain Vim keys. flash.nvim's f/t break with several cursors, and
  -- mini.pairs types extra closing quotes and brackets.
  for _, key in ipairs({ "f", "F", "t", "T", ";", "," }) do
    vim.keymap.set({ "n", "x", "o" }, key, key, { buffer = buf })
  end
  vim.b[buf].minipairs_disable = true

  if vim.fn.has("nvim-0.13") == 0 then return end
  local ns = vim.api.nvim_create_namespace("nvim.multicursor")

  local function map(mode, lhs, rhs, opts)
    opts.buffer = buf
    vim.keymap.set(mode, lhs, rhs, opts)
  end

  -- Leave a cursor at the main one, then move the main one with the motion
  local function add_then(motion)
    return function()
      local pos = vim.api.nvim_win_get_cursor(0)
      vim.api.nvim_buf_set_extmark(0, ns, pos[1] - 1, pos[2], {})
      vim.bo.follow = true -- from now on motions like w and $ move every cursor
      vim.cmd("normal! " .. motion)
    end
  end

  map("n", "<M-d>", add_then("*"), { desc = "Multicursor: add next match" })
  map("n", "<M-Down>", add_then("j"), { desc = "Multicursor: add below" })
  map("n", "<M-Up>", add_then("k"), { desc = "Multicursor: add above" })
  map("n", "<M-L>", "<Cmd>setlocal follow<CR>zq*", { desc = "Multicursor: add all matches" })

  map("n", "<Esc>", function()
    vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
    vim.bo.follow = false
  end, { desc = "Multicursor: clear" })

  local from
  local function click()
    from = vim.fn.getmousepos()
    return "<Cmd>setlocal follow<CR><C-LeftMouse>"
  end
  local function drag()
    local to = vim.fn.getmousepos()
    if not from or to.winid ~= from.winid or to.line == 0 or from.line == 0 then return end
    local col = vim.fn.virtcol({ from.line, from.column })
    for line = math.min(from.line, to.line), math.max(from.line, to.line) do
      local byte = vim.fn.virtcol2col(0, line, col)
      vim.api.nvim_buf_set_extmark(0, ns, line - 1, math.max(byte - 1, 0), {})
    end
  end
  -- Fast repeated clicks arrive as <M-2-LeftMouse> etc.; without these a quick
  -- second click would not remove the cursor
  for _, n in ipairs({ "", "2-", "3-", "4-" }) do
    map("n", "<M-" .. n .. "LeftMouse>", click, { expr = true, desc = "Multicursor: toggle at click" })
    map("n", "<M-" .. n .. "LeftDrag>", drag, { desc = "Multicursor: add on each dragged line" })
  end
end
