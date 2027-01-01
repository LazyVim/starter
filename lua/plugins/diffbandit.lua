return {
  "CoreyKaylor/diffbandit.nvim",
  -- Optional: fetch the ~250 KB prebuilt Rust core (pure Lua works without this)
  build = ":DiffBandit native install",
  cmd = { "DiffBandit", "DiffBanditLaunch" },
  opts = {},
}
