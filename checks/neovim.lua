local function check()
  assert(vim.g.colors_name == "ayu")
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  assert(normal.fg and not normal.bg, "transparent Normal must retain its foreground")

  vim.bo.filetype = "nix"
  assert(vim.bo.indentexpr:find("nvim-treesitter", 1, true))
  vim.bo.filetype = "no_such_language"
  assert(vim.bo.indentexpr == "", "stale indentexpr after filetype change")

  local example = vim.fn.tempname() .. ".nix"
  vim.fn.writefile({ "{ value = 1; }" }, example)
  vim.cmd.edit(vim.fn.fnameescape(example))
  local client
  assert(vim.wait(10000, function()
    client = vim.lsp.get_clients({ bufnr = 0, name = "nil_ls", method = "textDocument/documentHighlight" })[1]
    return client ~= nil
  end), "nil_ls did not attach")

  local function handlers()
    return #vim.api.nvim_get_autocmds({ group = "lsp_document_highlight", buffer = 0 })
  end
  assert(handlers() == 4)
  vim.lsp.buf_detach_client(0, client.id)
  assert(handlers() == 0)
  assert(vim.lsp.buf_attach_client(0, client.id))
  assert(handlers() == 4, "duplicate highlight handlers after LSP reconnect")
end

local ok, err = xpcall(check, debug.traceback)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
