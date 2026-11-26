-- Toggle ignored/hidden files from the file and grep pickers, keeping
-- LazyVim's own picker options
return {
  "ibhagwan/fzf-lua",
  opts = function(_, opts)
    local actions = require("fzf-lua").actions
    local toggles = {
      actions = {
        ["alt-i"] = { actions.toggle_ignore },
        ["alt-o"] = { actions.toggle_hidden },
      },
    }
    opts.files = vim.tbl_deep_extend("force", opts.files or {}, toggles)
    opts.grep = vim.tbl_deep_extend("force", opts.grep or {}, toggles)
    return opts
  end,
}
