local NODE_BIN = os.getenv("HOME") .. "/.local/share/mise/installs/node/lts/bin/node"

return {
  "zbirenbaum/copilot.lua",
  enabled = CopilotEnabled,
  opts = {
    copilot_node_command = NODE_BIN,
  },
}
