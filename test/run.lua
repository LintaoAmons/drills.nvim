-- Usage: nvim -l test/run.lua [path to nvim] [clean|config]
-- Starts another nvim, really presses each drill's steps and checks the result.
-- Finished drills are recorded in a temp dir. "config" loads your own config.
-- Versions without native multicursor skip the key presses.
local bin, mode = _G.arg[1] or vim.v.progpath, _G.arg[2] or "clean"
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, "S").source:sub(2))))
vim.env.VIMRUNTIME = nil -- or the child would use this version's runtime
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp .. "/cwd", "p")
package.path = root .. "/lua/?.lua;" .. package.path
local problems = require("drills.problems")

local chan
local function call(name, ...) return vim.fn.rpcrequest(chan, name, ...) end
local function lua(code, ...) return call("nvim_exec_lua", code, { ... }) end
local function start()
  local args = { bin, "--embed", "--headless" }
  if mode == "clean" then args[#args + 1] = "--clean" end
  chan = vim.fn.jobstart(args, { rpc = true, cwd = tmp .. "/cwd", env = { XDG_STATE_HOME = tmp .. "/state" } })
  if mode == "config" then vim.wait(4000) end
  lua([[vim.opt.rtp:append(...); vim.cmd.runtime("plugin/drills.lua")
    _G.notes = {}; vim.notify = function(m) table.insert(_G.notes, m) end
    vim.ui.select = function(items, opts) _G.menu = vim.tbl_map(opts.format_item, items) end]], root)
end
local function press(keys)
  call("nvim_input", keys)
  vim.wait(200)
end
-- Not a real mouse: sends Neovim the mouse events a terminal would, at the screen
-- position of each { line, col }
local function mouse(m)
  local function send(action, pos)
    local at = lua("vim.cmd.redraw(); return vim.fn.screenpos(0, ...)", pos[1], pos[2])
    call("nvim_input_mouse", "left", action, m.mod or "", 0, at.row - 1, at.col - 1)
    vim.wait(50)
  end
  if m.drag then
    send("press", m[1])
    for line = m[1][1] + 1, m[#m][1] do send("drag", { line, m[1][2] }) end
    send("release", m[#m])
  else
    for _, pos in ipairs(m) do send("press", pos); send("release", pos) end
  end
end
local function check()
  call("nvim_command", "DrillCheck")
  return lua("return table.remove(_G.notes)")
end
local failed = 0
local function expect(ok, what, detail)
  if not ok then failed = failed + 1 end
  print((ok and "ok    " or "FAIL  ") .. what .. (ok and "" or "\n" .. vim.inspect(detail)))
end

local rank, last, seen = { ["Every day"] = 1, Often = 2, ["Now and then"] = 3 }, 1, {}
for _, p in ipairs(problems) do
  expect(not seen[p.id] and p.why and rank[p.how_often] and rank[p.how_often] >= last, p.id .. ": unique id, has a reason, most common first")
  seen[p.id], last = true, rank[p.how_often] or last
end

start()
local native = lua([[return vim.fn.has("nvim-0.13")]]) == 1
for _, p in ipairs(problems) do
  lua("require('drills').open(...)", p.id)
  local note = check()
  local line = 1
  while p.start[line] == p.goal[line] do line = line + 1 end
  expect(vim.startswith(note, "Line " .. line .. ":"), p.id .. ": starting text fails and names the line", note)
  if native then
    for _, step in ipairs(p.steps) do
      if step.mouse then mouse(step.mouse) else press(step[1]) end
    end
    note = check()
    expect(note:find("Passed"), p.id .. ": passes after pressing the hinted keys", { note, call("nvim_buf_get_lines", 0, 0, -1, false) })
    expect(#lua("return vim.api.nvim_buf_get_extmarks(0, vim.api.nvim_create_namespace('nvim.multicursor'), 0, -1, {})") == 0,
      p.id .. ": <Esc> clears the cursors")
  else
    call("nvim_buf_set_lines", 0, 0, -1, false, p.goal)
    expect(check():find("Passed"), p.id .. ": goal text passes")
  end
  if p.faster then
    expect(note:find(p.faster[1], 1, true) or not native, p.id .. ": passing shows the faster way", note)
    call("nvim_command", "DrillReset")
    press(p.faster[1])
    expect(check():find("Passed"), p.id .. ": the faster way passes too", call("nvim_buf_get_lines", 0, 0, -1, false))
  end
  call("nvim_command", "DrillReset")
  expect(vim.deep_equal(call("nvim_buf_get_lines", 0, 0, -1, false), p.start), p.id .. ": reset")
end
call("nvim_buf_set_lines", 0, -1, -1, false, { "extra" })
expect(check():find("extra line"), "an extra line is reported")
call("nvim_buf_set_lines", 0, 1, -1, false, {})
expect(check():find("got nothing"), "a missing line is reported")
press("ihello<Esc>")
expect(#vim.fn.readdir(tmp .. "/cwd") == 0, "no files left in the working directory")
vim.fn.jobstop(chan)

start()
call("nvim_command", "Drill")
local menu = lua("return _G.menu")
expect(#menu == #problems and vim.iter(menu):all(function(s) return s:sub(1, 3) == "[x]" end), "finished marks survive a restart", menu)
vim.fn.jobstop(chan)
vim.fn.delete(tmp, "rf")
print(failed == 0 and "all passed" or failed .. " failed")
os.exit(failed == 0 and 0 or 1)
