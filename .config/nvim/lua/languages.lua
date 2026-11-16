local M = {}

---@class LanguageConfiguration
---@field indents table<string, LanguageConfigurationIndent>
---@field parser_filetypes table<string, string|string[]>
---@field syntax string[]

---@class LanguageConfigurationIndent
---@field expandtab boolean|nil
---@field indent number|nil
---@field trim boolean|nil
---@field autoindent boolean|nil

--- Strips the trailing whitespace in the current buffer
local function stripTrailingWhitespace()
  -- Check if the file is too big to run on
  local path = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
  local size = vim.fn.getfsize(path)

  if not size or size > 1.5 * 1024 * 1024 then
    print("Skipping trim due to file size > 1 MB")

    return
  end

  local c = vim.api.nvim_win_get_cursor(0)

  vim.cmd("%s/\\s\\+$//e")

  vim.api.nvim_win_set_cursor(0, c)
end

vim.api.nvim_create_user_command(
  "StripTrailingWhitespace",
  stripTrailingWhitespace,
  {
    desc = "Stripts the trailing whitespace from the current buffer",
  }
)

vim.filetype.add({
  extension = {
    mdc = "markdown",
  }
})

vim.filetype.add({
  filename = {
    ["opencode.json"] = "jsonc",
    ["tsconfig.json"] = "jsonc",
    ["tui.json"] = "jsonc",
   }
})

---@param indentSettings table<string, LanguageConfigurationIndent>
function M.registerIndentAutogroup(indentSettings)
  local indentgroup = vim.api.nvim_create_augroup("indent", {})
  local trimgroup = vim.api.nvim_create_augroup("trim_trailing_whitespace", {})

  for filetype, config in pairs(indentSettings) do
    setmetatable(config, { __index = {
      indent = nil,
      expandtab = false,
      trim = false,
      autoindent = true,
    } } )

    vim.api.nvim_create_autocmd(
      {"FileType"},
      {
        pattern = filetype,
        group = indentgroup,
        desc = "Indent settings for " .. filetype,
        callback = function()
          if config.indent then
            vim.opt_local.shiftwidth = config.indent
            vim.opt_local.tabstop = config.indent
          end

          if config.expandtab then
            vim.opt_local.expandtab = true
          end

          vim.api.nvim_clear_autocmds({ group = trimgroup, buffer = 0, event = "BufWritePre" })

          if config.trim then
            vim.api.nvim_create_autocmd(
              {"BufWritePre"},
              {
                group = trimgroup,
                buffer = 0,
                callback = stripTrailingWhitespace,
                desc = "Trim trailing whitespace on save",
              }
            )
          end

          if not config.autoindent then
            vim.opt_local.indentexpr = ""
          end
        end
      }
    )
  end
end

return M
