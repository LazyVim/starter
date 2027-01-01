-- Space d n: pick a package.json script (pnpm start, pnpm dev...) and run it with the
-- debugger attached. Breakpoints work in any file it loads, and in the processes it starts.
-- Space d T: a debug terminal, like VS Code's. Any Node command you type there is debugged.
-- Needs the dap.core and lang.typescript extras.
local function package_manager(dir)
  local locks = { ["pnpm-lock.yaml"] = "pnpm", ["yarn.lock"] = "yarn", ["package-lock.json"] = "npm" }
  local found = vim.fs.find(vim.tbl_keys(locks), { path = dir, upward = true })[1]
  return found and locks[vim.fs.basename(found)] or "npm"
end

local function debug_script()
  local file = vim.api.nvim_buf_get_name(0)
  local start = vim.bo.buftype == "" and file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd()

  -- The nearest package.json first, then those above it, so in a monorepo the app comes before the root
  local scripts = {}
  for _, path in ipairs(vim.fs.find("package.json", { path = start, upward = true, limit = math.huge })) do
    local ok, pkg = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
    local names = ok and type(pkg.scripts) == "table" and vim.tbl_keys(pkg.scripts) or {}
    table.sort(names)
    for _, name in ipairs(names) do
      table.insert(scripts, { name = name, command = pkg.scripts[name], dir = vim.fs.dirname(path) })
    end
  end
  if #scripts == 0 then
    return vim.notify("No package.json scripts found above " .. start, vim.log.levels.WARN)
  end

  vim.ui.select(scripts, {
    prompt = "Debug script",
    format_item = function(s)
      return ("%s  (%s)  %s"):format(s.name, vim.fs.basename(s.dir), s.command)
    end,
  }, function(s)
    if not s then
      return
    end
    local pm = package_manager(s.dir)
    require("dap").run({
      type = "pwa-node",
      request = "launch",
      name = pm .. " run " .. s.name,
      cwd = s.dir,
      runtimeExecutable = pm,
      runtimeArgs = { "run", s.name },
      console = "integratedTerminal",
      sourceMaps = true,
      skipFiles = { "<node_internals>/**", "**/node_modules/**" },
      resolveSourceMapLocations = { "**", "!**/node_modules/**" },
    })
  end)
end

local term_name = "Debug terminal"
local term_buf

local function show_terminal(buf)
  local win = vim.fn.bufwinid(buf)
  if win == -1 then
    vim.cmd("botright 15split")
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, buf)
  end
  return win
end

-- The panels normally open when a process starts. From the debug terminal that's every command,
-- so there they wait until one stops at a breakpoint
local function quiet_panels(dap)
  local init = dap.listeners.after.event_initialized
  local open = init.dapui_config
  if not open or dap.listeners.after.event_stopped.debug_terminal then
    return
  end
  local function from_terminal(session)
    while session.parent do
      session = session.parent
    end
    return session.config.name == term_name
  end
  init.dapui_config = function(session, ...)
    if not from_terminal(session) then
      open(session, ...)
    end
  end
  dap.listeners.after.event_stopped.debug_terminal = function(session, ...)
    if from_terminal(session) then
      open(session, ...)
    end
  end
end

local function debug_terminal()
  local dap = require("dap")
  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    local job = vim.b[term_buf].terminal_job_id
    if job and vim.fn.jobwait({ job }, 0)[1] == -1 then -- still running: go back to it
      vim.api.nvim_set_current_win(show_terminal(term_buf))
      return vim.cmd.startinsert()
    end
    vim.api.nvim_buf_delete(term_buf, { force = true })
  end

  quiet_panels(dap)
  -- Its own window, as the debug panels (where scripts go) close when a process ends
  dap.defaults["pwa-node"].terminal_win_cmd = function(config)
    if config.name ~= term_name then
      return dap.defaults.fallback.terminal_win_cmd(config)
    end
    term_buf = vim.api.nvim_create_buf(false, true)
    local win = show_terminal(term_buf)
    vim.schedule(function()
      vim.api.nvim_set_current_win(win)
      vim.cmd.startinsert()
    end)
    return term_buf, win
  end
  -- The debugger starts a shell, and everything run from that shell inherits it
  dap.run({
    type = "pwa-node",
    request = "launch",
    name = term_name,
    cwd = vim.fn.getcwd(),
    runtimeExecutable = vim.o.shell,
    runtimeArgs = { "-i" },
    console = "integratedTerminal",
    sourceMaps = true,
    skipFiles = { "<node_internals>/**", "**/node_modules/**" },
    resolveSourceMapLocations = { "**", "!**/node_modules/**" },
  })
end

return {
  "mfussenegger/nvim-dap",
  optional = true,
  keys = {
    { "<leader>dn", debug_script, desc = "Debug package.json Script" },
    { "<leader>dT", debug_terminal, desc = "Debug Terminal" },
    -- pnpm, tsx and your code are a process each: stop them all, and the debug terminal
    {
      "<leader>dt",
      function()
        require("dap").terminate({ all = true, hierarchy = true })
      end,
      desc = "Terminate",
    },
  },
}
