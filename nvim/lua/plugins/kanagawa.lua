return {
  {
    "rebelot/kanagawa.nvim",
    lazy = false, -- load at startup
    priority = 1000, -- ensure it loads before other start plugins
    opts = {
      -- You can customize the theme here
      transparent = false, -- set to true for transparent background
      theme = "dragon", -- options: "wave", "dragon", "lotus"
      overrides = function(colors)
        return {}
      end,
    },
    config = function(_, opts)
      -- Setup the theme with the options defined above
      require("kanagawa").setup(opts)

      -- Set the colorscheme
      vim.cmd("colorscheme kanagawa")
    end,
  },
}
