return {
  'linw1995/nvim-mcp',
  build = 'cargo install --path .',
  config = function()
    -- Git starts short-lived Neovim instances for commit and rebase messages.
    -- Do not advertise those instances as project MCP connections.
    for _, arg in ipairs(vim.fn.argv()) do
      if
        arg:match 'COMMIT_EDITMSG$'
        or arg:match 'MERGE_MSG$'
        or arg:match 'TAG_EDITMSG$'
        or arg:match 'git%-rebase%-todo$'
      then
        return
      end
    end

    require('nvim-mcp').setup {}
  end,
}
