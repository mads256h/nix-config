{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  keymap = mode: key: action: desc: {
    inherit mode key action;
    options = {
      silent = true;
      inherit desc;
    };
  };
  lua = code: { __raw = code; };
in
{
  imports = [ inputs.nixvim.homeModules.nixvim ];

  programs.nixvim = {
    enable = true;

    defaultEditor = true;

    nixpkgs.pkgs = pkgs;

    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;

    withPython3 = false;
    withRuby = false;

    opts = {
      number = true;
      relativenumber = true;

      autoindent = true;
      copyindent = true;
      expandtab = true;
      shiftround = true;
      shiftwidth = 2;
      smartindent = true;
      smarttab = true;
      softtabstop = 2;
      tabstop = 2;
    };

    colorschemes.onedark.enable = true;
    colorschemes.onedark.settings.transparent = true;

    colorscheme = "onedark";

    performance.byteCompileLua = {
      enable = true;
      plugins = true;
    };

    keymaps = [
      (keymap "n" "<c-c>" ''"+yy'' "Copy line to clipboard")
      (keymap "v" "<c-c>" ''"+y'' "Copy selection to clipboard")
      (keymap "n" "<c-v>" ''"+p'' "Paste from clipboard")

      (keymap "n" "gD" (lua "vim.lsp.buf.declaration") "Go to declaration")
      (keymap "n" "gd" (lua "vim.lsp.buf.definition") "Go to definition")
      (keymap "n" "gi" (lua "vim.lsp.buf.implementation") "Go to implementation")
      (keymap "n" "K" (lua "vim.lsp.buf.hover") "Hover")
      (keymap [ "n" "v" ] "<space>ca" (lua "vim.lsp.buf.code_action") "Code action")
      (keymap "n" "<space>ci" (lua "vim.diagnostic.setqflist") "Show problems")
      (keymap "n" "<space>rn" (lua "vim.lsp.buf.rename") "Rename")
      (keymap "n" "<space>f" (lua "function() vim.lsp.buf.format { async = true } end") "Format file")

      (keymap "n" "m" "<cmd>:Neotree toggle<CR>" "Toggle file tree")
    ];

    plugins.lualine.enable = true;

    plugins.treesitter = {
      enable = true;
      settings = {
        highlight.enable = true;
        indent.enable = true;
      };
    };
    plugins.treesitter-context.enable = true;
    plugins.treesitter-textobjects.enable = true;
    plugins.lspconfig.enable = true;
    plugins.cmp = {
      enable = true;
      settings = {
        sources = [
          { name = "nvim_lsp"; }
          { name = "luasnip"; }
          { name = "path"; }
        ];

        snippet = {
          expand = ''
            function(args)
              require('luasnip').lsp_expand(args.body)
            end
          '';
        };

        mapping = {
          "<C-p>" = "cmp.mapping.select_prev_item()";
          "<C-n>" = "cmp.mapping.select_next_item()";
          "<C-d>" = "cmp.mapping.scroll_docs(-4)";
          "<C-f>" = "cmp.mapping.scroll_docs(4)";
          "<C-Space>" = "cmp.mapping.complete()";
          "<C-e>" = "cmp.mapping.close()";
          "<CR>" = ''
            cmp.mapping.confirm {
              behavior = cmp.ConfirmBehavior.Replace,
              select = true,
            }
          '';
          "<Tab>" = ''
            function(fallback)
              if cmp.visible() then
                cmp.select_next_item()
              elseif require("luasnip").expand_or_jumpable() then
                require("luasnip").expand_or_jump()
              else
                fallback()
              end
            end
          '';
          "<S-Tab>" = ''
            function(fallback)
              if cmp.visible() then
                cmp.select_prev_item()
              elseif require("luasnip").jumpable(-1) then
                require("luasnip").jump(-1)
              else
                fallback()
              end
            end
          '';
        };
      };
    };
    lsp.servers =
      lib.genAttrs
        [
          "bashls"
          "systemd_ls"
          "jsonls"
          "clangd"
          "cmake"
          "rust_analyzer"
          "pyright"
          "ts_ls"
          "cssls"
          "eslint"
          "html"
          "omnisharp"
        ]
        (_: {
          enable = true;
        })
      // {
        nixd = {
          enable = true;
          config.settings = {
            nixpkgs = {
              # For flake.
              # This expression will be interpreted as "nixpkgs" toplevel
              # Nixd provides package, lib completion/information from it.
              # Resource Usage: Entries are lazily evaluated, entire nixpkgs takes 200~300MB for just "names".
              # Package documentation, versions, are evaluated by-need.
              expr = "import (builtins.getFlake(toString ./.)).inputs.nixpkgs { }";
            };
            options = {
              nixos = {
                expr = ''let flake = builtins.getFlake(toString ./.); in flake.nixosConfigurations."laptop-mads".options'';
              };
              home_manager = {
                expr = ''let flake = builtins.getFlake(toString ./.); in flake.nixosConfigurations."laptop-mads".options.home-manager.users.type.getSubOptions []'';
              };
            };
          };
        };
        ltex = {
          enable = true;
          package = pkgs.ltex-ls-plus;
          config.filetypes = [
            "markdown"
            "text"
            "gitcommit"
            "tex"
            "bibtex"
          ];
        };
      };

    plugins.lspkind.enable = true;
    plugins.luasnip.enable = true;
    plugins.lsp-signature.enable = true;
    plugins.cmp-nvim-lsp.enable = true;
    plugins.neo-tree.enable = true;
    plugins.vim-suda.enable = true;
    plugins.which-key.enable = true;
    plugins.gitsigns.enable = true;
    plugins.gitsigns.settings.signs = {
      add = {
        text = "+";
      };
      change = {
        text = "~";
      };
      delete = {
        text = "_";
      };
      topdelete = {
        text = "‾";
      };
      changedelete = {
        text = "~";
      };
    };

  };

  stylix.targets.nixvim.enable = false;
}
