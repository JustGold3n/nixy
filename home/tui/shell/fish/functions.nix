{
  cat = {
    description = "Preview images inline and display other files with bat";
    body = ''
      set -l imgs
      set -l rest

      for file in $argv
        switch (string lower -- "$file")
          case '*.png' '*.jpg' '*.jpeg' '*.gif' '*.bmp' '*.webp' '*.tiff' '*.ico'
            set --append imgs "$file"
          case '*'
            set --append rest "$file"
        end
      end

      for file in $imgs
        chafa "$file"
      end

      if test (count $rest) -gt 0; or test (count $imgs) -eq 0
        bat --theme=base16 --color=always --paging=never --tabs=2 --wrap=never --plain $rest
      end
    '';
  };

  fish_should_add_to_history = {
    argumentNames = ["command"];
    description = "Keep commands beginning with a space out of history";
    body = ''
      string match --quiet --regex '^ ' -- "$command"
      and return 1
      return 0
    '';
  };

  __suffix_editor.body = ''
    printf 'nvim %s' (string escape -- "$argv[1]")
  '';

  __suffix_jless.body = ''
    printf 'jless %s' (string escape -- "$argv[1]")
  '';

  __suffix_tabiew.body = ''
    printf 'tw %s' (string escape -- "$argv[1]")
  '';

  __suffix_open.body = ''
    printf 'xdg-open %s' (string escape -- "$argv[1]")
  '';
}
