set --global fish_greeting

# Override old universal theme colors, including in newly opened shells.
set --global fish_color_normal ffffff
set --global fish_color_param ffffff
set --global fish_color_autosuggestion 8e8aa0
set --global fish_color_comment ffffff
# Keep the typed prefix white and the suggested filename suffix grey.
set --global fish_pager_color_prefix ffffff --bold
set --global fish_pager_color_description 8e8aa0
set --global fish_pager_color_completion 8e8aa0

fish_vi_key_bindings
set --global fish_cursor_default block
set --global fish_cursor_insert line
set --global fish_cursor_replace_one underscore
set --global fish_cursor_visual block

# Suffix aliases, implemented as command-position abbreviations.
abbr --add --global suffix_editor --position command --regex '.*\.(nix|md|txt|yml|yaml|go)$' --function __suffix_editor
abbr --add --global suffix_jless --position command --regex '.*\.(json|jsonl)$' --function __suffix_jless
abbr --add --global suffix_tabiew --position command --regex '.*\.(csv|tsv|parquet|pqt|arrow|db|sqlite|xls|xlsx|xlsm|xlsb|fwf)$' --function __suffix_tabiew
abbr --add --global suffix_open --position command --regex '.*\.(png|jpg|jpeg|gif|pdf)$' --function __suffix_open

# Global aliases, implemented as anywhere abbreviations.
abbr --add --global --position anywhere G -- '| rg'
abbr --add --global --position anywhere L -- '| less'
abbr --add --global --position anywhere V -- '| nvim'
abbr --add --global --position anywhere H -- '| head'
abbr --add --global --position anywhere T -- '| tail'
abbr --add --global --position anywhere JQ -- '| jq'
abbr --add --global --position anywhere C -- '| wl-copy'
abbr --add --global --position anywhere NE -- '2>/dev/null'
abbr --add --global --position anywhere ND -- '>/dev/null'
abbr --add --global --position anywhere NUL -- '>/dev/null 2>&1'

bind --mode insert \e\[1\;5C forward-word
bind --mode insert \e\[1\;5D backward-word
for mode in insert default
  bind --mode $mode ctrl-backspace backward-kill-word
  bind --mode $mode ctrl-delete kill-word
end
bind --mode insert \cf _fzf_file_no_hidden
bind --mode insert \e\[A history-search-backward
bind --mode insert \e\[B history-search-forward
