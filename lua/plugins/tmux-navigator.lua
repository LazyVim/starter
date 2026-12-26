-- Ctrl+h j k l move between nvim splits and tmux panes as if they were one.
-- The tmux side is in niridori/riftdori's tmux.conf. Outside tmux these just move between splits.
return {
  "christoomey/vim-tmux-navigator",
  cmd = {
    "TmuxNavigateLeft",
    "TmuxNavigateDown",
    "TmuxNavigateUp",
    "TmuxNavigateRight",
    "TmuxNavigatePrevious",
  },
  keys = {
    { "<C-h>", "<cmd>TmuxNavigateLeft<cr>", desc = "Go left (split or tmux pane)" },
    { "<C-j>", "<cmd>TmuxNavigateDown<cr>", desc = "Go down (split or tmux pane)" },
    { "<C-k>", "<cmd>TmuxNavigateUp<cr>", desc = "Go up (split or tmux pane)" },
    { "<C-l>", "<cmd>TmuxNavigateRight<cr>", desc = "Go right (split or tmux pane)" },
  },
}
