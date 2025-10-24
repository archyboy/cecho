module themes

// ######### PUBLIC INTERFACE ##########

// color_code_map returns the map of color names to ANSI codes.
pub fn color_code_map() map[string]string {
    return {
        'black': '\x1b[30m'
        'red': '\x1b[31m'
        'green': '\x1b[32m'
        'yellow': '\x1b[33m'
        'blue': '\x1b[34m'
        'magenta': '\x1b[35m'
        'cyan': '\x1b[36m'
        'white': '\x1b[37m'
        'bright_black': '\x1b[90m'
        'bright_red': '\x1b[91m'
        'bright_green': '\x1b[92m'
        'bright_yellow': '\x1b[93m'
        'bright_blue': '\x1b[94m'
        'bright_magenta': '\x1b[95m'
        'bright_cyan': '\x1b[96m'
        'bright_white': '\x1b[97m'
        'bg_black': '\x1b[40m'
        'bg_red': '\x1b[41m'
        'bg_green': '\x1b[42m'
        'bg_yellow': '\x1b[43m'
        'bg_blue': '\x1b[44m'
        'bg_magenta': '\x1b[45m'
        'bg_cyan': '\x1b[46m'
        'bg_white': '\x1b[47m'
        'bold': '\x1b[1m'
        'underline': '\x1b[4m'
        'reset': '\x1b[0m'
    }
}

// get_theme returns the theme map for the given theme name.
pub fn get_theme(theme_name string, colors_map map[string]string) map[string]string {
    match theme_name {
        'light' { return light_code_theme(colors_map) }
        else { return dark_code_theme(colors_map) }
    }
}

// list_themes prints the available themes.
pub fn list_themes() {
    println('Available themes: dark, light, mix')
}

// ######### THEME IMPLEMENTATIONS ##########

pub fn dark_code_theme(colors_map map[string]string) map[string]string {
    return {
        'keyword': colors_map['bright_magenta']
        'string': colors_map['bright_green']
        'comment': colors_map['bright_black']
        'number': colors_map['bright_yellow']
        'type': colors_map['bright_cyan']
        'function': colors_map['bright_blue']
        'constant': colors_map['bright_red']
        'punct': colors_map['white']
        'ident': colors_map['white']
        'plain': colors_map['white']
    }
}

pub fn light_code_theme(colors_map map[string]string) map[string]string {
    return {
        'keyword': colors_map['blue']
        'string': colors_map['green']
        'comment': colors_map['bright_black']
        'number': colors_map['red']
        'type': colors_map['cyan']
        'function': colors_map['magenta']
        'constant': colors_map['yellow']
        'punct': colors_map['black']
        'ident': colors_map['black']
        'plain': colors_map['black']
    }
}