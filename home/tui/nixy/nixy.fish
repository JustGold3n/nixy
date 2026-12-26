function __nixy_command
    set -l words (commandline -opc)
    set -l skip_value false
    for word in $words[2..-1]
        if test "$skip_value" = true
            set skip_value false
            continue
        end
        switch $word
            case --host --config
                set skip_value true
            case '-*'
                continue
            case '*'
                echo $word
                return 0
        end
    end
    return 1
end

function __nixy_using_command
    set -l subcommand (__nixy_command)
    test (count $subcommand) -gt 0; and contains -- $subcommand $argv
end

complete -c nixy -f
complete -c nixy -l help -s h -d 'Show command reference'
complete -c nixy -n 'not __nixy_command >/dev/null' -l host -r -d 'Target flake host (default: nixtop)'
complete -c nixy -n 'not __nixy_command >/dev/null' -l config -r -a '(__fish_complete_directories)' -d 'Configuration directory'

for entry in \
    'status:System overview' 'doctor:Check system health' \
    'build:Build without activation' 'test:Activate temporarily' \
    'rebuild:Activate and make boot default' 'boot:Prepare next boot' \
    'check:Validate flake' 'update:Update all or named inputs' \
    'edit:Edit configuration' 'diff:Review configuration changes' \
    'generations:List rollback generations' 'rollback:Activate previous generation' \
    'desktop:Suzuha controls' 'logs:Recent system and desktop logs' \
    'battery:Battery status and charging controls' 'power:Choose power profile' \
    'keepawake:Control idle locking and suspend' 'gc:Collect unused store paths' \
    'prune:Delete older generations' 'boot-menu:Refresh boot entries' 'help:Command reference'
    set -l parts (string split -m 1 : -- $entry)
    complete -c nixy -n 'not __nixy_command >/dev/null' -a $parts[1] -d $parts[2]
end
complete -c nixy -n '__nixy_using_command desktop' -a 'settings restart launcher clipboard'
complete -c nixy -n '__nixy_using_command logs' -a 'desktop system battery security'
complete -c nixy -n '__nixy_using_command battery' -a 'status panel care full'
complete -c nixy -n '__nixy_using_command power' -a 'balanced power-saver performance'
complete -c nixy -n '__nixy_using_command keepawake' -a 'status on off toggle'
complete -c nixy -n '__nixy_using_command prune' -a '7d 14d 30d 90d'
complete -c nixy -n '__nixy_using_command prune rollback' -l yes -d 'Skip interactive confirmation'
complete -c nixy -n '__nixy_using_command edit' -F
complete -c nixy -n '__nixy_using_command build test rebuild boot check' -l show-trace -d 'Show Nix evaluation traces'
