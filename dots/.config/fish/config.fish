# Add ~/.local/bin to PATH portably
fish_add_path -g ~/.local/bin

# Commands to run in interactive sessions can go here
if status is-interactive
    # No greeting
    #set fish_greeting

    # Kuromi
    function fish_greeting
        if test $COLUMNS -ge 57
            kuromi
        end
    end

    # Use starship
    function starship_transient_prompt_func
        starship module character
    end
    if test "$TERM" != "linux"
        starship init fish | source
        enable_transience
    end

    # Colors
    if test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
        cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt
    end

    # Aliases
    # kitty doesn't clear properly so we need to do this weird printing
    alias clear "printf '\033[2J\033[3J\033[1;1H'"
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    alias pamcan pacman

    # Fall back to yay when pacman -S/-Si/-Ss cannot find a package
    function _pacman_should_fallback_to_yay
        set -l is_sync 0
        set -l is_search 0
        set -l skip_next 0
        set -l after_dashdash 0
        set -l targets

        for arg in $argv
            if test $skip_next -eq 1
                set skip_next 0
                continue
            end
            if test $after_dashdash -eq 1
                set -a targets $arg
                continue
            end
            if test "$arg" = "--"
                set after_dashdash 1
                continue
            end
            switch "$arg"
                case '--sync' '-S*'
                    set is_sync 1
                    if string match -qr '^-[^-]*s' -- "$arg"
                        set is_search 1
                    end
                case '--search'
                    set is_search 1
                case '--config' '--dbpath' '--root' '--cachedir' '--arch' '--color' '--assume-installed' '--ignore' '--ignoregroup' '--overwrite' '--hookdir' '--gpgdir' '--logfile' '--sysroot' '-b' '-r'
                    set skip_next 1
                case '-*'
                    continue
                case '*'
                    set -a targets $arg
            end
        end

        test $is_sync -eq 1; or return 1
        if test $is_search -eq 1
            return 0
        end
        test (count $targets) -gt 0; or return 1
        not command pacman -Sddp -- $targets >/dev/null 2>&1
    end

    function pacman --wraps=pacman
        command pacman $argv
        set -l ret $status
        if test $ret -ne 0 -a $ret -lt 128; and _pacman_should_fallback_to_yay $argv
            echo ":: Not found in pacman, falling back to yay..." >&2
            yay $argv
            return $status
        end
        return $ret
    end

    function sudo --wraps=sudo
        if test (count $argv) -ge 1; and contains -- "$argv[1]" pacman pamcan
            set -l pacman_args $argv[2..-1]
            command sudo pacman $pacman_args
            set -l ret $status
            if test $ret -ne 0 -a $ret -lt 128; and _pacman_should_fallback_to_yay $pacman_args
                echo ":: Not found in pacman, falling back to yay..." >&2
                yay $pacman_args
                return $status
            end
            return $ret
        end
        command sudo $argv
    end
    alias q 'qs -c ii'
    if test "$TERM" != "linux"
        alias ls 'eza --icons=auto'
    end
    if test "$TERM" = "xterm-kitty"
        alias ssh 'kitten ssh'
    end
    alias cd.. 'cd ..'
    alias .. 'cd ..'
    alias ... 'cd ../..'
    # Update commands. Pass -y to skip confirmation prompts (--noconfirm)
    function update
        argparse y -- $argv; or return
        set -l flags
        set -q _flag_y; and set flags --noconfirm
        sudo pacman -Syu $flags
    end

    function update-yay
        argparse y -- $argv; or return
        set -l flags
        set -q _flag_y; and set flags --noconfirm
        yay -Syu $flags
    end

    function upd
        update $argv; and update-yay $argv
    end

    function mount-efi
        sudo mount --mkdir /dev/nvme0n1p1 /mnt/efi
    end

    function umount-efi
        if sudo umount /mnt/efi
            sudo rmdir /mnt/efi
        else
            echo "Unmount failed (drive might be busy). Directory was not removed."
        end
    end

    function tower-remount
    set shares $argv
    test (count $shares) -eq 0; and set shares data appdata ssd
    for s in $shares
        sudo systemctl stop mnt-tower-$s.automount mnt-tower-$s.mount
        sudo systemctl start mnt-tower-$s.automount
        ls /mnt/tower/$s >/dev/null;     and echo "$s mounted"
        end
    end

    alias kuromi 'cat $HOME/.config/fish/ascii/kuromi'

end
