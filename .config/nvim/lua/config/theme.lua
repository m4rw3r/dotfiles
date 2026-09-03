local default_theme = "catppuccin-mocha"
local theme_file = vim.fn.stdpath("state") .. "/theme"

local function read_theme()
  local file = io.open(theme_file, "r")
  if not file then
    return default_theme
  end

  local theme = file:read("*l")
  file:close()

  return theme and vim.list_contains(vim.fn.getcompletion("", "color"), theme) and theme or default_theme
end

local function apply_theme()
  vim.cmd.colorscheme(read_theme())
end

local M = {}

---@param use fun(pkg: PaqPlusPlugin|string): nil
function M.setup(use)
  use({
    "RRethy/nvim-base16",
    config = function()
      local base16 = require("base16-colorscheme")
      local hl = base16.highlight

      -- Change floating window decoration background
      vim.api.nvim_create_autocmd({ "VimEnter", "ColorScheme" }, {
        group = vim.api.nvim_create_augroup("Color", {}),
        pattern = "*",
        callback = function ()
          if (vim.g.colors_name == "base16-tomorrow" or vim.g.colors_name == "base16-tomorrow-night") then
            hl.NormalFloat = { guifg = base16.colors.base05, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm05, ctermbg = base16.colors.cterm01 }
            hl.FloatBorder = { guifg = base16.colors.base02, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm02, ctermbg = base16.colors.cterm01 }

            -- Better for markdown headings
            hl.DiffAdd     = { guifg = base16.colors.base0B, guibg = base16.colors.base02, gui = nil, guisp = nil, ctermfg = base16.colors.cterm0B, ctermbg = base16.colors.cterm02 }
            hl.DiffChange  = { guifg = base16.colors.base03, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm03, ctermbg = base16.colors.cterm01 }
            hl.DiffDelete  = { guifg = base16.colors.base08, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm08, ctermbg = base16.colors.cterm01 }
            hl.DiffText    = { guifg = base16.colors.base0D, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm0D, ctermbg = base16.colors.cterm01 }
            hl.DiffAdded   = { guifg = base16.colors.base0B, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm0B, ctermbg = base16.colors.cterm01 }
            hl.DiffFile    = { guifg = base16.colors.base08, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm08, ctermbg = base16.colors.cterm01 }
            hl.DiffNewFile = { guifg = base16.colors.base0B, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm0B, ctermbg = base16.colors.cterm01 }
            hl.DiffLine    = { guifg = base16.colors.base0D, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm0D, ctermbg = base16.colors.cterm01 }
            hl.DiffRemoved = { guifg = base16.colors.base08, guibg = base16.colors.base01, gui = nil, guisp = nil, ctermfg = base16.colors.cterm08, ctermbg = base16.colors.cterm01 }
          end
        end
      })
    end,
    cmds = {
      {
        "Dark",
        "colorscheme base16-tomorrow-night",
        { desc = "Switch colorscheme to dark" }
      },
      {
        "Light",
        "colorscheme base16-tomorrow",
        { desc = "Switch colorscheme to light" }
      }
    },
  })
  use({
    "catppuccin/nvim",
    as = "catppuccin",
    config = function()
      require("catppuccin")

      apply_theme()
    end
  })

  vim.api.nvim_create_autocmd("Signal", {
    group = vim.api.nvim_create_augroup("Theme", { clear = true }),
    pattern = "SIGUSR1",
    callback = apply_theme,
  })
end

return M
