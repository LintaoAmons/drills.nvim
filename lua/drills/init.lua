-- Design:
-- * The drill buffer is buftype=nofile, so :write always fails on it and autosave
--   cannot leave files in the working directory.
-- * Only finished drills are stored, as { [drill id] = date }. Edited text is not.
-- * Multicursor is native in Neovim 0.13+, not implemented here. Older versions can
--   still edit and check.
local M = {}

local cursors = vim.api.nvim_create_namespace("nvim.multicursor") -- see :h mcursor-clear
local errors = vim.api.nvim_create_namespace("drills")
local state_file = vim.fs.joinpath(vim.fn.stdpath("state"), "drills.json")

local function load_done()
  local file = io.open(state_file)
  if not file then return {} end
  local text = file:read("*a")
  file:close()
  return vim.json.decode(text)
end

local function mark_done(id)
  local done = load_done()
  done[id] = os.date("%Y-%m-%d")
  vim.fn.mkdir(vim.fs.dirname(state_file), "p")
  local file = assert(io.open(state_file, "w"))
  file:write(vim.json.encode(done))
  file:close()
end

local function find(id)
  for _, problem in ipairs(require("drills.problems")) do
    if problem.id == id then return problem end
  end
end

local function current()
  local problem = find(vim.b.drill_id)
  if not problem then vim.notify("Move to the drill buffer first (:Drill to pick one)", vim.log.levels.WARN) end
  return problem
end

local function scratch(lines)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  return buf
end

local function guide_lines(problem)
  local lines = { "Goal", "" }
  vim.list_extend(lines, problem.goal)
  vim.list_extend(lines, { "", "Why this way", "", problem.why, "", "Hints", "" })
  if vim.fn.has("nvim-0.13") == 0 then
    vim.list_extend(lines, { "This Neovim has no native multicursor. The keys that add cursors need 0.13+.", "" })
  end
  for i, step in ipairs(problem.steps) do
    lines[#lines + 1] = ("%d. %s  %s"):format(i, step[1], step[2])
  end
  return vim.list_extend(lines, { "", "<M-d> means Option-d",
    "f, t, ; and , are plain Vim here and mini.pairs is off, so your own mappings do not change the hints.",
    "", ":DrillCheck check   :DrillReset start over   :Drill pick another" })
end

function M.open(id)
  local problem = assert(find(id), "No such drill: " .. id)
  vim.cmd.tabnew()
  local empty = vim.api.nvim_get_current_buf()
  local buf = scratch(problem.start)
  vim.b[buf].drill_id = id
  vim.api.nvim_win_set_buf(0, buf)
  vim.api.nvim_buf_delete(empty, { force = true })

  require("drills.keys")(buf)

  local guide = scratch(guide_lines(problem))
  vim.bo[guide].modifiable = false
  local win = vim.api.nvim_open_win(guide, false, { split = "right" })
  vim.wo[win].wrap = true
end

function M.pick()
  local done = load_done()
  vim.ui.select(require("drills.problems"), {
    prompt = "Pick a drill",
    format_item = function(p) return ("%s %-12s  %s"):format(done[p.id] and "[x]" or "[ ]", p.how_often, p.title) end,
  }, function(p)
    if p then M.open(p.id) end
  end)
end

function M.check()
  local problem = current()
  if not problem then return end
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local wrong, marks = {}, {}
  for i = 1, math.max(#lines, #problem.goal) do
    local got, want = lines[i], problem.goal[i]
    if got ~= want then
      local message = not want and "extra line" or ("expected %q"):format(want)
      wrong[#wrong + 1] = ("Line %d: %s, got %s"):format(i, message, got and ("%q"):format(got) or "nothing")
      if got then marks[#marks + 1] = { lnum = i - 1, col = 0, message = message } end
    end
  end
  vim.diagnostic.set(errors, 0, marks)
  if #wrong == 0 then
    mark_done(problem.id)
    local faster = problem.faster
    vim.notify("Passed: " .. problem.title .. (faster and ("\nFaster here: %s\n%s"):format(faster[1], faster[2]) or ""))
  else
    vim.notify(table.concat(wrong, "\n"), vim.log.levels.WARN)
  end
end

function M.reset()
  local problem = current()
  if not problem then return end
  vim.api.nvim_buf_clear_namespace(0, cursors, 0, -1)
  vim.diagnostic.reset(errors, 0)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, problem.start)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
end

return M
