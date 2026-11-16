---@type table<string, true>
local registered_configs = {}

---@param prefix string|nil
---@return string[]
local get_active_client_names = function(prefix)
  local names = vim
    .iter(vim.lsp.get_clients())
    :map(function(client)
      return client.name
    end)
    :filter(function(name)
      return prefix == nil or name:sub(1, #prefix) == prefix
    end)
    :unique()
    :totable()

  table.sort(names)

  return names
end

---@param prefix string|nil
---@return string[]
local get_configured_client_names = function(prefix)
  local names = {}

  for name in pairs(registered_configs) do
    if prefix == nil or name:sub(1, #prefix) == prefix then
      table.insert(names, name)
    end
  end

  table.sort(names)

  return names
end

local function trigger_filetype_lsp_autocmds()
  vim.cmd.doautoall("nvim.lsp.enable FileType")
end

---@param names string[]
---@return string[]
local function get_valid_config_names(names)
  local valid_names = {}

  for name in vim.iter(names):unique() do
    if name:find("*", 1, true) or vim.lsp.config[name] == nil then
      vim.notify(("Invalid server name '%s'"):format(name))
    else
      table.insert(valid_names, name)
    end
  end

  return valid_names
end

---@type PaqPlusPlugin
local M = {
  "neovim/nvim-lspconfig",
  keys = {
    { "n", "<leader>d", vim.lsp.buf.definition, { desc = "Jump to definition" } },
    { "n", "<leader>D", vim.lsp.buf.type_definition, { desc = "Jump to type-definition" } },
    { "n", "K", vim.lsp.buf.hover, { desc = "Show symbol information" } },
    { "n", "<leader>K", vim.lsp.buf.signature_help, { desc = "Displays signature help" } },
    -- { "n", "<leader>e", vim.diagnostic.open_float },
  },
  cmds = {
    {
      "LspStart",
      function(info)
        local names = get_valid_config_names(next(info.fargs) and info.fargs or get_configured_client_names())

        if next(names) then
          vim.lsp.enable(names, true)
        end
      end,
      {
        desc = "Enable the given servers, or all configured servers if none are supplied",
        nargs = "*",
        complete = get_configured_client_names,
      },
    },
    {
      "LspRestart",
      function(info)
        local names = get_valid_config_names(next(info.fargs) and info.fargs or get_active_client_names())

        if next(names) then
          vim.lsp.enable(names, false)
          vim.lsp.enable(names, true)
        end
      end,
      {
        desc = "Restart the given servers, or all active servers if none are supplied",
        nargs = "*",
        complete = get_active_client_names,
      },
    },
    {
      "LspStop",
      function(info)
        local names = get_valid_config_names(next(info.fargs) and info.fargs or get_active_client_names())

        if next(names) then
          vim.lsp.enable(names, false)
        end
      end,
      {
        desc = "Disable and stop the given servers, or all active servers if none are supplied",
        nargs = "*",
        complete = get_active_client_names,
      },
    },
    {
      -- Reintroduce LspLog, it is missing after NeoVim 0.11.2
      "LspLog",
      function()
        vim.cmd(string.format('tabnew %s', vim.lsp.get_log_path()))
      end,
      {
        desc = 'Opens the Nvim LSP client log.',
      },
    },
  },
}

function M.config()
  local function configLsp(name, cfg)
    -- This is new but does not properly configure or enable the LSPs without enabling
    vim.lsp.config(name, cfg)
    registered_configs[name] = true
    vim.lsp.enable(name)

    -- Deprecated, but works as of 0.12-dev
    --
    --local lsp = require("lspconfig")
    --
    --lsp[name].setup(cfg)
  end

  configLsp("psalm", {
    cmd = {"phpenv", "php", "./vendor/bin/psalm", "--language-server"},
    flags = { debounce_text_changes = 150 },
  })

  configLsp("rust_analyzer", {})
  -- configLsp("ts_ls", {})

  -- Better typescript support compared to ts_ls
  -- npm install -g @vtsls/language-server
  configLsp("vtsls", {})

  -- Requires lua-language-server
  --
  -- Download the suitable archive from https://github.com/LuaLS/lua-language-server/releases
  -- Unpack in ~/.local/share/lua-language-server
  --   mkdir ~/.local/share/lua-language-server && tar xvzf lua-language-server-*.tar.gz -C ~/.local/share/lua-language-server
  -- Create link
  --   ln -s ~/.local/share/lua-language-server/bin/lua-language-server ~/.local/bin/lua-language-server
  configLsp("lua_ls", {
    filetypes = { "lua" },
    settings = {
      Lua = {
        diagnostics = {
          enable = true,
          globals = { "vim" },
        },
        runtime = {
          path = vim.split(package.path, ";"),
          version = "LuaJIT",
        },
        telemetry = {
          enable = false,
        },
        workspace = {
          library = vim.api.nvim_get_runtime_file("", true),
          checkThirdParty = false,
        },
      },
    },
  })

  -- Requires vscode-langservers-extracted, which includes ESLint LSP:
  --
  -- npm install --global vscode-langservers-extracted@4.8.0
  configLsp("eslint", {
    settings = {
      workingDirectory = { mode = "auto" },
    },
  })

  -- TODO: GraphQL LSP
  -- TODO: Java LSP

  -- Manually trigger autocmd here since it may have already fired before this plugin loaded.
  trigger_filetype_lsp_autocmds()
end

return M
