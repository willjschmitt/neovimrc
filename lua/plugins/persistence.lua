-- Restores the working directory's session when nvim starts on a directory
-- (`nvim .`), which is how tmux-resurrect relaunches nvim panes. The session
-- is also saved on every buffer switch and focus loss, not just on a clean
-- exit, so it survives tmux or the machine going down.
--
-- Plain `nvim` still opens the dashboard, where `s` restores the session.

-- Mirrors persistence.nvim's own `need` check: only save when a real file
-- buffer is open, so an empty nvim doesn't clobber a good session.
local function has_file_buffers()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.bo[buf].buflisted
      and vim.bo[buf].buftype == ""
      and vim.api.nvim_buf_get_name(buf) ~= ""
      and vim.fn.isdirectory(vim.api.nvim_buf_get_name(buf)) == 0
      and not vim.tbl_contains({ "gitcommit", "gitrebase", "jj" }, vim.bo[buf].filetype)
    then
      return true
    end
  end
  return false
end

return {
  "folke/persistence.nvim",
  init = function()
    local group = vim.api.nvim_create_augroup("willjschmitt_persistence", { clear = true })

    vim.api.nvim_create_autocmd("VimEnter", {
      group = group,
      nested = true,
      callback = function()
        if vim.fn.argc() ~= 1 or vim.fn.isdirectory(vim.fn.argv(0)) == 0 then
          return
        end
        local dir_buf = vim.api.nvim_get_current_buf()
        require("persistence").load()
        -- Drop the leftover directory buffer from `nvim .` if the session
        -- replaced it.
        if vim.api.nvim_buf_is_valid(dir_buf) and vim.fn.bufwinid(dir_buf) == -1 then
          pcall(vim.api.nvim_buf_delete, dir_buf, { force = true })
        end
      end,
    })

    vim.api.nvim_create_autocmd({ "BufEnter", "FocusLost" }, {
      group = group,
      callback = function()
        if vim.v.vim_did_enter == 0 or vim.g.SessionLoad then
          return
        end
        local ok, persistence = pcall(require, "persistence")
        if ok and persistence.active() and has_file_buffers() then
          persistence.save()
        end
      end,
    })
  end,
}
