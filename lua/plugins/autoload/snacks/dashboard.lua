math.randomseed(os.time())
local lolseed = math.random(1, 1000000)
local base_project_name = vim.fn.fnamemodify(vim.fn.getcwd(), ':t')

local function long_project_name()
  return #base_project_name >= 15
end

local function is_git_project()
  return vim.fn.isdirectory(vim.fn.getcwd() .. '/.git') == 1
end

local function is_github_project()
  return vim.fn.system('git remote get-url origin'):find('github.com', 1, true)
    ~= nil
end

-- Formats `fj pr search` output like `utility github prs`: 4 PRs, titles cut at 58 chars.
local forgejo_prs_cmd = [[fj pr search | awk '
  NR == 1 || NR > 5 { next }
  {
    i = index($0, ": "); num = substr($0, 1, i - 1); title = substr($0, i + 2); author = ""
    if (match(title, / \(by [^)]*\)$/)) { author = substr(title, RSTART + 5, RLENGTH - 6); title = substr(title, 1, RSTART - 1) }
    printf "%s (%s)\n%s\n\n", num, author, (length(title) > 58 ? substr(title, 1, 55) "..." : title)
  }
  END { if (NR <= 1) print "No pull requests are open." }']]

local function project_name()
  if long_project_name() then
    local cwd = vim.fn.getcwd()
    local parts = vim.split(cwd, '/')
    return table.concat({ parts[#parts - 1] or '', parts[#parts] }, '/')
  else
    return base_project_name
  end
end

local function wide_viewport()
  return vim.o.columns >= 125
end

local function tall_viewport()
  return vim.o.lines >= 45
end

local function big_viewport()
  return wide_viewport() and tall_viewport()
end

local function project_header()
  local command = 'figlet -f rectangles -w 60 "%s"'

  if long_project_name() then
    command = 'echo && echo "' .. project_name() .. '"'
  end

  return string.format(
    command .. ' | lolcat --seed=' .. lolseed,
    project_name():gsub('^.', string.upper)
  )
end

--- Pads a shell command with trailing blank lines to push the
--- [Process exited 0] message below the visible terminal height.
local function padded_cmd(cmd, height)
  return string.format('%s; printf "\\n%%.0s" $(seq 1 %d)', cmd, height)
end

return {
  enabled = true,
  width = 60,
  formats = {
    key = function(item)
      return {
        { '[', hl = 'special' },
        { item.key, hl = 'key' },
        { ']', hl = 'special' },
      }
    end,
  },
  -- stylua: ignore
  sections = {
    {
      section = 'terminal',
      cmd = 'lolcat --seed=' .. lolseed .. ' $XDG_CONFIG_HOME/dvim/assets/logo/pretzl.cat',
      -- 19 high to cut off the [Process exited 0] message.
      height = 19, indent = 10, padding = 0,
      ttl = 0,
    },

    -- PANE 1
    {
      title = "Actions\n ",
      gap = 1, indent = 1, padding = 2,
      { icon = ' ', key = 'n', desc = 'New File',      action = ':ene | startinsert' },
      { icon = ' ', key = 'r', desc = 'Recent Files',  action = ":lua Snacks.dashboard.pick('oldfiles')" },
      { icon = ' ', key = 'f', desc = 'Find File',     action = ":lua Snacks.dashboard.pick('files')" },
      { icon = ' ', key = 'g', desc = 'Find Text',     action = ":lua Snacks.dashboard.pick('live_grep')", },
      { icon = ' ', key = 'q', desc = 'Quit',          action = ':qa' },
    },

    {
      title = "Configuration\n ",
      gap = 1, indent = 1, padding = 2,
      { icon = ' ', key = 'c', desc = 'Neovim',        action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})", },
      { icon = '󰒲 ', key = 'l', desc = 'Lazy',          action = ':Lazy', enabled = package.loaded.lazy ~= nil },
      { icon = '󰕥 ', key = 'h', desc = 'Check health',  action = ':checkhealth' },
    },

    { section = 'startup' },

    -- PANE 2
    function()
      local cmds = {
        {
          icon = ' ', title = 'Project',
          indent = 1, height = long_project_name() and 4 or 6,
          cmd = project_header(),
          enabled = big_viewport() and is_git_project(),
          key = 'e', action = ';e',
        },
        {
          icon = ' ', title = "Git status\n ",
          indent = 1, height = 6,
          cmd = padded_cmd('git changes', 6),
          enabled = big_viewport() and is_git_project(),
          key = 's', action = ';g',
        },

        {
          icon = ' ', title = "Pull requests\n ",
          indent = 1, height = is_github_project() and 3 or 11,
          cmd = is_github_project() and padded_cmd('git prs -n', 3) or padded_cmd(forgejo_prs_cmd, 11),
          enabled = big_viewport() and is_git_project(),
          key = 'p', action = function()
            if is_github_project() then
              Snacks.picker.gh_pr()
            else
              vim.system({ 'fj', 'pr', 'browse' })
            end
          end,
        },

        {
          icon = ' ', title = "Notifications\n ",
          indent = 1, height = 11,
          cmd = padded_cmd('git notifications', 11),
          enabled = big_viewport() and is_git_project() and is_github_project(),
          key = 'm', action = function()
            vim.ui.open(
              string.format(
                'https://github.com/notifications?query=repo:%s',
                vim.fn.system('git origin')
              )
            )
          end,
        },
      }

      return vim.tbl_map(function(cmd)
        return vim.tbl_extend('force', {
          pane = 2,
          section = 'terminal',
          indent = 1, padding = 1, height = 11,
          ttl = 0,
          enabled = Snacks.git.get_root() ~= nil
        }, cmd)
      end, cmds)
    end,
  },
}
