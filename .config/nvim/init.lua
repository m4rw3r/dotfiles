-- Do not use the experimental bytecode cache
-- Slower with it enabled in NVIM v0.12.0-dev LuaJIT 2.1.1703358377
vim.loader.enable(false)

-- Configuration
local indent = 4
local XDG_DATA_HOME = vim.env.XDG_DATA_HOME or vim.env.HOME .. "/.local/share"
local backupdir = XDG_DATA_HOME .. "/nvim/backup//"
local swapdir = XDG_DATA_HOME .. "/nvim/swap//"
local undodir = XDG_DATA_HOME .. "/nvim/swap/"
local viewdir = XDG_DATA_HOME .. "/nvim/view//"
local theme_file = vim.fn.stdpath("state") .. "/theme"
local default_theme = "catppuccin-mocha"
local themes = {
  ["base16-tomorrow"] = true,
  ["base16-tomorrow-night"] = true,
  ["catppuccin-latte"] = true,
  ["catppuccin-frappe"] = true,
  ["catppuccin-macchiato"] = true,
  ["catppuccin-mocha"] = true,
}

local function read_theme()
  local file = io.open(theme_file, "r")
  if not file then
    return default_theme
  end

  local theme = file:read("*l")
  file:close()

  return themes[theme] and theme or default_theme
end

local function apply_theme()
  vim.cmd.colorscheme(read_theme())
end

-- Skip some unused built-in plugins
vim.g.loaded_zipPlugin = true
vim.g.loaded_tarPlugin = true
vim.g.loaded_gzip = true
-- We do not use netrw
vim.g.loaded_netrw = true
vim.g.loaded_netrwSettings = true
vim.g.loaded_netrwPlugin = true
vim.g.loaded_netrwFileHandlers = true
-- Or advanced matching
vim.g.loaded_matchit = true
vim.g.loaded_remote_plugins = true
vim.g.loaded_2html_plugin = true
-- Skip FZF since we use FZY
vim.g.loaded_fzf = true
-- Do not load old filetype.vim, use the new filetype.lua
vim.g.do_filetype_lua = true
vim.g.did_load_filetypes = false
-- Disable the integration providers, we only run lua here
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0

local paqPlus = require("paq-plus")

paqPlus.bootstrap({
  before = function()
    -- Create required folders
    for _, d in pairs({ backupdir, swapdir, undodir, viewdir }) do
      vim.fn.system("mkdir -p '" .. d .. "'")
    end
  end
})
paqPlus.init(function(use)
  -- We need the base plugin manager
  use({ "savq/paq-nvim" })

  -- Lua bytecode cache to speed up launching
  use({ "tweekmonster/startuptime.vim" })

  -- Utilities
  --
  -- Automatically sets the working-directory to the detected project root if any
  use({ "ygm2/rooter.nvim" })
  -- Fuzzy finder for files, and in files
  -- use(require("config.telescope"))
  use(require("config.snacks"))

  -- UI
  --
  -- Status-line replacement
  use({
    "nvim-lualine/lualine.nvim",
    requires = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local lualine = require("lualine")

      lualine.setup({
        options = {
          theme = "auto",
        },
        sections = {
          lualine_a = {"mode"},
          lualine_b = {"branch"},
          lualine_c = {
            { "filename", path = 1 },
          },
          lualine_x = {"encoding", "fileformat", "filetype"},
          lualine_y = {"progress"},
          lualine_z = {"location"},
        },
      })
    end
  })
  -- Rainbow parenthesis using treesitter
  use({ "HiPhish/rainbow-delimiters.nvim" })
  -- Show colors like #f0f
  use({
    "catgoose/nvim-colorizer.lua",
    -- Deprecated: "norcalli/nvim-colorizer.lua",
    config = function()
      local colorizer = require("colorizer")

      colorizer.setup()
    end
  })
  -- File navigator
  use(require("config.nvim-tree"))
  -- Fast completion UI
  use(require("config.blink-cmp"))

  -- Language integration
  --
  -- LSP
  use(require("config.nvim-lspconfig"))
  -- Syntax highlighting
  use(require("config.treesitter"))
  -- Language diagnostics
  use({
    "folke/trouble.nvim",
    requires = { "nvim-tree/nvim-web-devicons" },
    config = function()
      require("trouble").setup({})
    end
  })

  -- Colorschemes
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

      -- vim.cmd("colorscheme base16-tomorrow-night")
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

  use({
    "MeanderingProgrammer/render-markdown.nvim",
    requires = { "nvim-treesitter/nvim-treesitter" },
    config = function()
      -- FIXME: Headings need background colours
      require('render-markdown').setup({
        file_types = { "markdown", "codecompanion" },
        render_modes = true,
        latex = { enabled = false },
        overrides = {
          buftype = {
            -- Make sure we trim the space around code-blocks in hover
            nofile = {
              anti_conceal = { enabled = false },
              code = { border = "hide", style = "normal" }
            },
          },
          filetype = {
            -- But override the filetype of codecompanion to show full code-blocks
            codecompanion = {
              code = { style = "full", border = "thick", sign = false },
            },
          }
        },
      })
    end
  })

  use({
    "folke/which-key.nvim",
    keys = {
      {
        "",
        "<leader>?",
        function() require("which-key").show({ global = false }) end,
        { desc = "Buffer Local Keymaps (which-key)" },
      },
    },
    -- config = function() require("which-key").setup() end,
  })
end)

vim.api.nvim_create_autocmd("Signal", {
  group = vim.api.nvim_create_augroup("Theme", { clear = true }),
  pattern = "SIGUSR1",
  callback = apply_theme,
})

-- Files
vim.opt.fileencoding = "utf-8"
vim.opt.fileencodings = "ucs-bom,utf-8"
vim.opt.binary = true -- Allow binary file ediding without mangling to UTF-8
vim.opt.eol = false -- Do not append linebreak at EOF
vim.opt.backup = true -- Backup files
vim.opt.undofile = true -- Save undo in files
-- We have to replace the list to avoid having backups in the current folder
vim.opt.backupdir = { backupdir }
vim.opt.directory = { swapdir }
vim.opt.undodir = undodir
vim.opt.viewdir = viewdir

-- Tabs and indent
vim.opt.tabstop = indent
vim.opt.shiftwidth = indent
vim.opt.foldenable = false

-- UI
vim.opt.showcmd = true -- Show incomplete commands
vim.opt.hidden = true -- Allow buffer-switching without save
vim.opt.timeoutlen = 500 -- Quicker timeout on commands
vim.opt.ttimeoutlen = 10 -- Quicker timeout on key-combinations
vim.opt.list = true -- Show tabs, line-breaks, trailing spaces, end of line
vim.opt.listchars = { eol = "¬", nbsp = "¬" , tab = "▸ ", trail = "·" , precedes = "«", extends = "»" }
vim.opt.display:append("uhex") -- Show invalid unicode characters as hex
vim.opt.relativenumber = true -- Relative line-numbers in the gutter
vim.opt.number = true -- Show line number on the current line
vim.opt.cursorline = true -- Highlight the current line
vim.opt.signcolumn = "number" -- Show signs in the number column
vim.opt.splitbelow = true -- Split pane below by default
vim.opt.splitright = true -- Split pane to the right by default
vim.opt.scrolloff = 5 -- Always allow 5 empty "lines" beyond start and end of file
vim.opt.winborder = "solid" -- Rounded borders for floating windows

vim.diagnostic.config({
  virtual_text = false,
  -- virtual_lines = {
  --   -- Show diagnostics on current line only
  --   current_line = true,
  -- },
  signs = true,
  float = {
    -- border = vim.opt.winborder,
    -- We have no solid border in diagnostics
    border = { " ", " ", " ", " ", " ", " ", " ", " " },
    format = function(diagnostic)
      return string.format(
        "%s (%s) [%s]",
        diagnostic.message,
        diagnostic.source,
        diagnostic.code or diagnostic.user_data.lsp.code
      )
    end,
  },
})

-- Search
vim.opt.showmatch = true
vim.opt.ignorecase = true -- Ignore case for search
vim.opt.smartcase = true -- Ignore case by default, but swap to case-sensitive
                         -- search as soon as at least one uppercase letter is used

-- Font and Color
vim.opt.termguicolors = true -- Enable 24-bit RGB in the terminal UI

-- Keybindings
vim.g.mapleader = " "
vim.opt.omnifunc = "v:lua.vim.lsp.omnifunc"

vim.keymap.set("i", "jj", "<Esc>", { silent = true }) -- Quick exit of insert-mode
-- Do not allow arrows while editing
vim.keymap.set("i", "<Left>", "<NOP>", { silent = true })
vim.keymap.set("i", "<Down>", "<NOP>", { silent = true })
vim.keymap.set("i", "<Up>", "<NOP>", { silent = true })
vim.keymap.set("i", "<Right>", "<NOP>", { silent = true })
-- Visual navigation using hjkl even over multiple lines
vim.keymap.set("n", "j", "gj", { noremap = false, silent = true })
vim.keymap.set("n", "k", "gk", { noremap = false, silent = true })
vim.keymap.set("v", "j", "gj", { noremap = false, silent = true })
vim.keymap.set("v", "k", "gk", { noremap = false, silent = true })
vim.keymap.set("n", "<F3>", "<cmd>noh<CR>", { silent = true, desc = "Toggle search highlight" })
vim.keymap.set("", "<Leader>j", "<cmd>bnext<CR>", { noremap = false, desc = "Cycle to next buffer" })
vim.keymap.set("", "<Leader>k", "<cmd>bprevious<CR>", { noremap = false, desc = "Cycle to previous buffer" })
vim.keymap.set("", "<Leader>w", "<cmd>bp|bd #<CR>", { noremap = false, desc = "Close the current buffer" })
vim.keymap.set("n", "[d", vim.diagnostic.goto_prev, { noremap = false })
vim.keymap.set("n", "]d", vim.diagnostic.goto_next, { noremap = false })
vim.keymap.set("n", "<Leader>v", "<c-v>", { noremap = false }) -- Make sure we can do vertical selection in Windows Terminal
-- vim.keymap.set("n", "K", vim.lsp.buf.hover) -- Set this here to not reset it and fail with E31 No Such Mapping

-- TODO: Move to config file
local momentary_virtual_lines_active = false
local function close_diagnostic_virtual_lines()
  if momentary_virtual_lines_active then
    local current_config = vim.diagnostic.config().virtual_lines
    if type(current_config) == "table" and current_config.current_line == true then
        vim.diagnostic.config({ virtual_lines = false })
    end
    momentary_virtual_lines_active = false
  end
end
vim.keymap.set("n", "<Leader>e", function()
  if momentary_virtual_lines_active then
    close_diagnostic_virtual_lines()
  else
    vim.diagnostic.config({ virtual_lines = { current_line = true } })

    momentary_virtual_lines_active = true
  end
end, { desc = "Show diagnostics for current line using momentary diagnostic virtual lines", remap = true })
vim.keymap.set("n", "<Leader>E", vim.diagnostic.open_float, { desc = "Show diagnostics for current line in floating window" })

local augroup = vim.api.nvim_create_augroup("MomentaryVirtualLines", { clear = true })

vim.api.nvim_create_autocmd("CursorMoved", {
  group = augroup,
  pattern = "*",
  callback = close_diagnostic_virtual_lines,
})

local languages = require("languages")

languages.registerIndentAutogroup(require("config.languages").indents)

local kitty = require("kitty")

-- Easier window pane navigation using Ctrl + hjkl, with Kitty integration
vim.keymap.set("", "<C-h>", kitty.navigate("h", "left"), { silent = false, noremap = true })
vim.keymap.set("", "<C-j>", kitty.navigate("j", "bottom"), { silent = false, noremap = true })
vim.keymap.set("", "<C-k>", kitty.navigate("k", "top"), { silent = false, noremap = true })
vim.keymap.set("", "<C-l>", kitty.navigate("l", "right"), { silent = false, noremap = true })
