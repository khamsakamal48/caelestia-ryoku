# managed by caelestia-ryoku fixes/kitty (install.sh)
# Ryoku renders fish's colours for the desktop's light mode, but kitty stays
# dark. Terminal palette names follow whatever background kitty has.
if test "$TERM" = xterm-kitty
    set -g fish_color_normal normal
    set -g fish_color_command blue
    set -g fish_color_keyword magenta
    set -g fish_color_quote green
    set -g fish_color_redirection cyan
    set -g fish_color_end magenta
    set -g fish_color_error red
    set -g fish_color_param normal
    set -g fish_color_option cyan
    set -g fish_color_comment brblack
    set -g fish_color_selection --reverse
    set -g fish_color_operator magenta
    set -g fish_color_escape cyan
    set -g fish_color_autosuggestion brblack
    set -g fish_color_cancel red
    set -g fish_color_search_match --reverse
    set -g fish_color_valid_path --underline

    set -g fish_pager_color_progress brblack
    set -g fish_pager_color_prefix blue
    set -g fish_pager_color_completion normal
    set -g fish_pager_color_description brblack
    set -g fish_pager_color_selected_background --reverse

    # fzf uses the last value given for each colour. -1 is the terminal's own.
    set -gx FZF_DEFAULT_OPTS "$FZF_DEFAULT_OPTS --color=fg:-1,bg:-1,hl:4,fg+:-1,bg+:-1,hl+:12,info:8,prompt:4,pointer:5,marker:5,spinner:8,header:8,border:8"
end
