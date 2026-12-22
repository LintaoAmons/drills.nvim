local function cmd(name, fn, desc)
  vim.api.nvim_create_user_command(name, function() require("drills")[fn]() end, { desc = desc })
end

cmd("Drill", "pick", "Pick a drill")
cmd("DrillCheck", "check", "Check the current drill")
cmd("DrillReset", "reset", "Restore the starting text")
