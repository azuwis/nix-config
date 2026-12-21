{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkEnableOption mkOption;
  cfg = config.programs.lazyvim;
in
{
  options.programs.lazyvim =
    let
      pluginsOptionType =
        let
          inherit (lib.types)
            listOf
            oneOf
            package
            str
            submodule
            ;
        in
        listOf (oneOf [
          package
          (submodule {
            options = {
              name = mkOption { type = str; };
              path = mkOption { type = package; };
            };
          })
        ]);
    in
    {
      enable = mkEnableOption "LazyVim";

      plugins = mkOption {
        type = pluginsOptionType;
        default = with pkgs.vimPlugins; [
          LazyVim
          blink-cmp
          bufferline-nvim
          conform-nvim
          flash-nvim
          friendly-snippets
          fzf-lua
          gitsigns-nvim
          grug-far-nvim
          lazydev-nvim
          lualine-nvim
          neo-tree-nvim
          noice-nvim
          nui-nvim
          nvim-lint
          nvim-lspconfig
          nvim-treesitter
          nvim-treesitter-textobjects
          nvim-ts-autotag
          persistence-nvim
          plenary-nvim
          snacks-nvim
          todo-comments-nvim
          tokyonight-nvim
          trouble-nvim
          ts-comments-nvim
          which-key-nvim
          {
            name = "catppuccin";
            path = catppuccin-nvim;
          }
          {
            name = "mini.ai";
            path = mini-nvim;
          }
          {
            name = "mini.icons";
            path = mini-nvim;
          }
          {
            name = "mini.pairs";
            path = mini-nvim;
          }
        ];
      };

      extraPackages = mkOption {
        default = [ ];
        example = lib.literalExpression ''
          [ pkgs.ripgrep ]
        '';
        type = with lib.types; listOf package;
      };

      extraPlugins = mkOption {
        type = pluginsOptionType;
        default = [ ];
      };

      excludePlugins = mkOption {
        type = pluginsOptionType;
        default = [ ];
      };

      finalPackage = mkOption {
        type = lib.types.package;
        readOnly = true;
      };

      config = mkOption {
        type = with lib.types; attrsOf path;
        default = { };
      };

      treesitterParsers = mkOption {
        default = [ ];
        example = lib.literalExpression ''
          [ "nix" pkgs.vimPlugins.nvim-treesitter-parsers.yaml ]
        '';
        type =
          with lib.types;
          listOf (oneOf [
            str
            package
          ]);
      };
    };

  config = lib.mkIf cfg.enable {
    environment.shellAliases = {
      vi = "nvim";
      vim = "nvim";
    };
    environment.systemPackages = [ cfg.finalPackage ];
    environment.variables.EDITOR = "nvim";

    programs.lazyvim = {
      # vscode-langservers-extracted contains css/eslint/html/json/markdown language servers,
      # but needs nodejs, adding 170M to the closure size
      extraPackages = with pkgs; [
        # LazyVim
        lua-language-server
        stylua
        # fzf-lua
        fd
        fzf
        ripgrep
      ];

      treesitterParsers = [
        "csv"
        "json5"
        "regex"
      ];

      finalPackage =
        let
          mkEntryFromDrv =
            drv:
            if lib.isDerivation drv then
              {
                name = "${lib.getName drv}";
                path = drv;
              }
            else
              drv;
          lazyvimPlugins = pkgs.linkFarm "lazyvim-plugins" (
            map mkEntryFromDrv (lib.subtractLists cfg.excludePlugins cfg.plugins ++ cfg.extraPlugins)
          );
          lazyvimConfig = pkgs.linkFarm "lazyvim-config" (
            lib.mapAttrsToList (name: value: {
              name = if (lib.hasSuffix ".lua" value) then "lua/plugins/${name}.lua" else name;
              path = value;
            }) cfg.config
          );
          treesitterParsers = pkgs.symlinkJoin {
            name = "treesitter-parsers";
            paths =
              let
                parserStrings = builtins.filter builtins.isString cfg.treesitterParsers;
                parserPackages = builtins.filter lib.isDerivation cfg.treesitterParsers;
              in
              (pkgs.vimPlugins.nvim-treesitter.withPlugins (
                plugins: lib.attrVals parserStrings plugins ++ parserPackages
              )).dependencies;
          };
        in
        (pkgs.wrapNeovimUnstable pkgs.neovim-unwrapped {
          plugins = [ pkgs.vimPlugins.lazy-nvim ];
          withRuby = false;
          luaRcContent = ''
            vim.g.lazyvim_check_order = false
            require("lazy").setup({
              defaults = {
                lazy = true,
              },
              dev = {
                path = "${lazyvimPlugins}",
                patterns = { "" },
                fallback = false,
              },
              rocks = {
                enabled = false,
              },
              spec = {
                { "LazyVim/LazyVim", import = "lazyvim.plugins" },
                -- The following configs are needed for fixing lazyvim on nix
                -- Disable mason.nvim, use programs.lazyvim.extraPackages
                { "mason-org/mason-lspconfig.nvim", enabled = false },
                { "mason-org/mason.nvim", enabled = false },
                -- import/override with your plugins
                { import = "plugins" },
                -- Treesitter parsers handled by programs.lazyvim.treesitterParsers,
                -- put this line at the end of spec to clear ensure_installed
                {
                  "nvim-treesitter/nvim-treesitter",
                  build = false,
                  opts = function(_, opts)
                    -- function form bypasses LazyVim's opts_extend which would APPEND ensure_installed instead of clearing it
                    -- nvim-treesitter main ignores ensure_installed, but LazyVim validates it's a table
                    opts.ensure_installed = {}
                    -- point to Nix-managed parser/queries bundle so LazyVim.treesitter.get_installed() discovers them
                    opts.install_dir = "${treesitterParsers}"
                  end,
                },
              },
              performance = {
                rtp = {
                  -- Needed for [lazyvim config](https://www.lazyvim.org/configuration/general)
                  paths = {
                    "${lazyvimConfig}",
                  },
                },
              },
            })
          '';
        }).overrideAttrs
          (old: {
            doCheck = true;
            checkPhase = ''
              runHook preCheck

              lazy_plugins() {
                $out/bin/nvim -i NONE --headless -c ':lua for _, plugin in ipairs(require("lazy").plugins()) do if plugin.name ~= "lazy.nvim" then io.stdout:write(plugin.name .. "\n") end end' -c 'q' | sort
              }

              nix_plugins() {
                ls -1 "${lazyvimPlugins}" | sort
              }

              echo "Comparing plugins provided by Nix and required by LazyVim, should output nothing:"
              diff -u --label provided_by_nix <(nix_plugins) --label required_by_lazyvim <(lazy_plugins)

              runHook postCheck
            '';
            runtimeDeps = (old.runtimeDeps or [ ]) ++ cfg.extraPackages;
          });
    };
  };
}
