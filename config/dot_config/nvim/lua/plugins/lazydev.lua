-- [LSP] Lua development environment with library type definitions.
return {
  "lazydev.nvim",
  src = "https://github.com/folke/lazydev.nvim",
  deps = {
    -- Type definitions only; lazydev passes them to lua_ls, so never :packadd.
    { src = "https://github.com/jocades/rex-types" },
  },
  ft = "lua",
  after = function()
    require("lazydev").setup({
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        { path = "snacks.nvim", words = { "Snacks" } },
        { path = "lz.n", words = { "lz%.n" } },
        { path = "rex-types/types", words = { "rex%.%a" } },
      },
    })
  end,
}
