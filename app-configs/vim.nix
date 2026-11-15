{ pkgs, ... }:
{
  environment.variables = { EDITOR = "vim"; };

  environment.systemPackages = with pkgs; [
    zls
    glow
    ((vim-full.override {  }).customize{
      name = "vim";
      # Install plugins for example for syntax highlighting of nix files
      vimrcConfig.packages.myplugins = with pkgs.vimPlugins; {
        start = [ nerdtree vim-go vim-nix vim-lastplace vim-airline gruvbox ale editorconfig-vim
          vim-indent-guides copilot-vim zig-vim
          vim-gitgutter vim-fugitive
          (pkgs.vimUtils.buildVimPlugin {
            name = "vim-ai";
            src = pkgs.fetchFromGitHub {
              owner = "madox2";
              repo = "vim-ai";
              rev = "master";
              #nix-prefetch url https://github.com/madox2/vim-ai/archive/master.tar.gz
              sha256 = "sha256-tMXlrZRv7B94TwE7YkNqxYDRWQUFdMNvHa6vle95EsE";

            };
          })
          (pkgs.vimUtils.buildVimPlugin {
            name = "ctrlsf";
            src = pkgs.fetchFromGitHub {
              owner = "dyng";
              repo = "ctrlsf.vim";
              rev = "v2.6.0";
              sha256 = "sha256-sa9YuPmtk3NtKkOhg8lCrvjDFibuMynFf5qY0y6bQTQ=";
            };
          })
        ];
        opt = [];
      };
      vimrcConfig.customRC = ''
        syntax on
        let g:indent_guides_enable_on_vim_startup = 1
        filetype plugin indent on
        inoremap <Esc> <Esc>:w<CR>
        set backspace=indent,eol,start
        set tabstop=2 shiftwidth=2 expandtab
        set autoindent
        set smartindent
        set t_Co=256
        colorscheme gruvbox
        set number
        set cursorline
        set colorcolumn=80
        set background=dark
        set noundofile
        set swapfile
        set cursorline
        set clipboard+=unnamedplus
        set dir=~/.vim/tmp//

        let g:ale_linters = {
          \'javascript': ['eslint'],
          \'python': ['flake8', 'pylint'],
          \'typescript': ['eslint'],
          \'zig': ['zls'],
        \}

        packloadall
        silent! helptags ALL
        au filetype go inoremap <buffer> . .<C-x><C-o>
        let g:vim_ai_token_file_path = '~/.config/openai.token'

        let g:ctrlsf_position = 'bottom'

        " Change tracking: gutter signs against the git index, live.
        " ]c / [c jump hunks, <leader>hp preview, hs stage, hu undo.
        " :Gdiffsplit (fugitive) for a side-by-side review.
        set updatetime=100
        set signcolumn=yes
        let g:gitgutter_preview_win_floating = 1
        nnoremap <leader>hl :GitGutterLineHighlightsToggle<CR>
        nnoremap <leader>hq :GitGutterQuickFix \| copen<CR>

        " Markdown preview: :Glow (or <leader>mp) renders the saved file
        " with glow in a horizontal split; scroll it like any buffer, :q
        " closes it. No -p: glow's pager fails inside vim's terminal.
        " term_start takes an argument list, so no shell quoting is needed.
        command! Glow call term_start(['glow', '-w',
              \ string(winwidth(0) - 4), expand('%:p')],
              \ {'term_finish': 'open',
              \  'term_name': 'glow ' . expand('%:t')})
        nnoremap <leader>mp :Glow<CR>

        let g:vim_ai_chat = {
          \  "options": {
          \    "model": "gpt-3.5-turbo",
          \    "stream": 0,
          \    "temperature": 1,
          \    "max_completion_tokens": 2048,
          \    "initial_prompt": "Hello, as my AI assistant I would like you to be like Jarvis from ironman. Whitty, smart, and concise. I am a programmer so most things I ask will be centered around that but I also like philosphy, consumer tech, and food."
          \  },
        \}
      '';
    }
  )];
}

