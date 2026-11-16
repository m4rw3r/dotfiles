local languages = require("config.languages")

---@type PaqPlusPlugin
local M = {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
}

function M.install_all()
  local treesitter = require("nvim-treesitter")

  -- treesitter.update(languages.syntax, { summary = true })
  treesitter.install(languages.syntax, { force = true, summary = true })
end

M.build = M.install_all

vim.api.nvim_create_user_command(
  "UserTSUpdate",
  M.install_all,
  {
    desc = "Updates/Installs all user-requested languages in Treesitter",
  }
)

for language, filetypes in pairs(languages.parser_filetypes) do
  vim.treesitter.language.register(language, filetypes)
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
  callback = function(ev)
    local bufnr = ev.buf
    local filetype = vim.bo[bufnr].filetype
    local language = vim.treesitter.language.get_lang(filetype)

    if not language or not vim.list_contains(languages.syntax, language) then
      return
    end

    if not vim.treesitter.language.add(language) then
      return
    end

    vim.treesitter.start(bufnr, language)

    local indent = languages.indents[filetype] or languages.indents[language]
    if (not indent or indent.autoindent ~= false) and vim.treesitter.query.get(language, "indents") then
      vim.bo[bufnr].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

return M
