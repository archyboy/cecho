module main

import os
import rand
import time
import strings

// Import our modules - only languages and themes are used directly
import languages
import themes

// ######### ENHANCED DEBUG SYSTEM ##########
struct DebugInfo {
    mode string    // 'stdin', 'file', 'mix', 'color'
    filename string
    bytes_read int
    lines_processed int
    lang_detected string
    lang_scores map[string]int
    theme_used string
    input_source string // 'pipe', 'file', 'args'
}

struct SummaryInfo {
    mode string
    filename string
    input_source string
    bytes_processed int
    lines_processed int
    lang_detected string
    lang_forced string
    theme_used string
    processing_time i64
    error_count int
}

fn debug_print(debug_mode bool, message string) {
    if debug_mode {
        eprintln('DEBUG: $message')
    }
}

fn debug_print_info(debug_mode bool, info DebugInfo) {
    if !debug_mode {
        return
    }
    
    eprintln('=== DEBUG INFORMATION ===')
    eprintln('Mode: $info.mode')
    if info.filename != '' {
        eprintln('Filename: $info.filename')
    }
    eprintln('Bytes read: $info.bytes_read')
    eprintln('Lines to process: $info.lines_processed')
    eprintln('Input source: $info.input_source')
    
    if info.lang_detected != '' {
        eprintln('Language detected: $info.lang_detected')
    }
    
    if info.lang_scores.len > 0 {
        eprintln('Language scores:')
        for lang, score in info.lang_scores {
            eprintln('  $lang: $score')
        }
    }
    
    if info.theme_used != '' {
        eprintln('Theme: $info.theme_used')
    }
    eprintln('=========================')
}

fn debug_print_sample(debug_mode bool, sample string, max_lines int) {
    if !debug_mode {
        return
    }
    
    lines := sample.split_into_lines()
    mut limit := max_lines
    if lines.len < max_lines {
        limit = lines.len
    }
    eprintln('DEBUG: First $limit lines of input sample:')
    for i := 0; i < limit; i++ {
        eprintln('  [${i+1}] ${lines[i]}')
    }
    if lines.len > max_lines {
        eprintln('  ... and ${lines.len - max_lines} more lines')
    }
}

fn print_summary(info SummaryInfo) {
    eprintln("\n=== cecho SUMMARY ===")
    eprintln("Mode: $info.mode")
    if info.filename != '' {
        eprintln("File: $info.filename")
    }
    eprintln("Input source: $info.input_source")
    eprintln("Bytes processed: $info.bytes_processed")
    eprintln("Lines processed: $info.lines_processed")
    
    if info.lang_forced != '' {
        eprintln("Language: $info.lang_forced (forced)")
    } else if info.lang_detected != '' {
        eprintln("Language: $info.lang_detected (auto-detected)")
    } else {
        eprintln("Language: mix (fallback)")
    }
    
    eprintln("Theme: $info.theme_used")
    eprintln("Processing time: ${info.processing_time}ms")
    if info.error_count > 0 {
        eprintln("Errors: $info.error_count")
    }
    eprintln("=====================")
}

// ######### USAGE & LIST ##########
fn print_usage() {
    println('Usage: cecho [OPTIONS] [COLOR|mix|FILE] [your text or filename]')
    println('COLOR can be a named color, a hex #RRGGBB, or combined like fg:bg_name')
    println('Options:')
    println('  --list           Show available colors')
    println('  --help           Show this help')
    println('  --lang=LANG      Force language (e.g., python, v)')
    println('  --theme=THEME    Theme name (dark|light) or mix')
    println('  --no-auto-theme  Do not attempt auto theme detection')
    println('  --list-themes    Show available themes')
    println('  --list-langs     Show available languages')
    println('  --seed=N         Use numeric seed for deterministic coloring')
    println('  --debug          Enable debug output')
    println('  --show-sum       Show summary after processing')
    println('Examples:')
    println('  cecho red Hello')
    println('  cecho #ff8800 Hello')
    println('  cecho #ff8800:bg_blue "fg hex + background name"')
    println('  echo "hi  there" | cecho blue')
    println('  cat big.txt | cecho mix')
    println('  cecho --lang=python --theme=dark myfile.py')
    println('  cecho --lang=v myfile.v')
    println('  cecho --show-sum myfile.v')
}

// ######### LIST_COLORS( map_col ) ##########
fn list_colors(map_col map[string]string) {
    mut keys := map_col.keys()
    keys = keys.filter(it != 'reset')
    keys.sort()
    println('Available colors: ${keys.join(", ")}')
    println('You can also use hex codes like #RRGGBB for foreground.')
}

// ######### LIST_LANGUAGES ##########
fn list_languages() {
    supported_langs := languages.get_supported_languages()
    println('Available languages: ${supported_langs.join(", ")}')
}

// ######### PRINT_COLORED( code, text, reset ) ##########
fn print_colored(code string, text string, reset string) {
    print('${code}${text}${reset}')
}

// ######### STRINGS_COLORIZE_MIX_LINE( colors, line, reset ) ##########
fn strings_colorize_mix_line(colors []string, line string, reset string) string {
    mut sb := strings.new_builder(line.len + 32)
    mut i := 0
    for i < line.len {
        c := line[i]
        if c.is_space() {
            start := i
            for i < line.len && line[i].is_space() {
                i++
            }
            sb.write_string(line[start..i])
        } else {
            start := i
            for i < line.len && !line[i].is_space() {
                i++
            }
            word := line[start..i]
            idx := rand.intn(colors.len) or { 0 }
            choice := colors[idx]
            sb.write_string('${choice}${word}${reset}')
        }
    }
    return sb.str()
}

// ######### PRINT_MIX_STREAM( colors, reset ) ##########
// Streaming read preserving blank lines and EOF.
fn print_mix_stream(colors []string, reset string) {
    // If args contain text after 'mix', print that once (non-streaming)
    if os.args.len > 2 && !os.args[2].starts_with('-') {
        text := os.args[2..].join(' ')
        print(strings_colorize_mix_line(colors, text, reset))
        return
    }

    mut reader := os.stdin()
    buf_size := 4096
    mut buf := []u8{len: buf_size}
    mut partial := []u8{}
    for {
        n := reader.read(mut buf) or { 0 }
        if n == 0 {
            if partial.len > 0 {
                line := partial.bytestr()
                colored := strings_colorize_mix_line(colors, line, reset)
                print(colored)
            }
            break
        }
        mut i := 0
        for i < n {
            b := buf[i]
            if b == u8(`\n`) {
                line := partial.bytestr()
                colored := strings_colorize_mix_line(colors, line, reset)
                println(colored)
                partial = []u8{}
            } else {
                partial << b
            }
            i++
        }
    }
}

// ######### READ_STDIN_ALL( ) ##########
fn read_stdin_all() string {
    mut reader := os.stdin()
    mut content := []u8{}
    buf_size := 4096
    mut buf := []u8{len: buf_size}
    
    for {
        n := reader.read(mut buf) or { break }
        if n == 0 {
            break
        }
        content << buf[0..n]
    }
    
    return content.bytestr()
}

// ######### PARSE_HEX_RGB( hex ) ##########
// Accepts "#RRGGBB" or "RRGGBB" and returns (r,g,b) and success flag.
fn parse_hex_rgb(hex string) (int, int, int, bool) {
    s := if hex.starts_with('#') { hex[1..] } else { hex }
    if s.len != 6 {
        return 0, 0, 0, false
    }
    mut u := u64(0)
    for ch in s {
        u = u << 4
        match ch {
            `0` ... `9` { u |= u64(ch - `0`) }
            `a` ... `f` { u |= u64(10 + ch - `a`) }
            `A` ... `F` { u |= u64(10 + ch - `A`) }
            else { return 0, 0, 0, false }
        }
    }

    r := int((u >> 16) & 0xff)
    g := int((u >> 8) & 0xff)
    b := int(u & 0xff)
    return r, g, b, true
}

// ######### MAKE_24BIT_FG( r,g,b ) ##########
// Returns ANSI 24-bit foreground escape for given RGB.
fn make_24bit_fg(r int, g int, b int) string {
    return '\x1b[38;2;${r};${g};${b}m'
}

// ######### MAKE_24BIT_BG( r,g,b ) ##########
// Returns ANSI 24-bit background escape for given RGB.
fn make_24bit_bg(r int, g int, b int) string {
    return '\x1b[48;2;${r};${g};${b}m'
}

// ######### PARSE_COLOR_SPEC( spec, color_map ) ##########
// Parses a color spec which can be:
//  - named (e.g., "red")
//  - hex (e.g., "#ff8800")
//  - combined "fg_spec:bg_spec" where bg_spec can be name or hex
// Returns the full ANSI prefix (fg+bg) or empty string on failure.
fn parse_color_spec(spec string, color_map map[string]string) string {
    parts := spec.split(':')
    fg_spec := parts[0].to_lower()
    mut bg_spec := ''
    if parts.len > 1 {
        bg_spec = parts[1].to_lower()
    }

    mut out := ''

    // parse foreground
    if fg_spec.len > 0 && fg_spec[0] == `#` {
        r, g, b, ok := parse_hex_rgb(fg_spec)
        if ok {
            out += make_24bit_fg(r, g, b)
        }
    } else if fg_spec != '' {
        if val := color_map[fg_spec] {
            out += val
        }
    }

    // parse background if present
    if bg_spec != '' {
        if bg_spec[0] == `#` {
            r, g, b, ok := parse_hex_rgb(bg_spec)
            if ok {
                out += make_24bit_bg(r, g, b)
            }
        } else {
            if val := color_map[bg_spec] {
                out += val
            } else if val := color_map['bg_${bg_spec}'] {
                out += val
            }
        }
    }

    return out
}

// helper: used earlier in color branch when reading file failed
fn positions_print_fallback(pos []string, usable_codes []string, reset string) {
    if pos.len > 0 {
        print(strings_colorize_mix_line(usable_codes, pos.join(' '), reset))
    }
}

// ######### MAIN ##########
fn main() {
    colors_map := themes.color_code_map()

    // basic arg parsing for flags (simple)
    mut arg_lang := ''
    mut arg_theme := ''
    mut auto_theme := true
    mut seed_given := false
    mut seed_val := u64(0)
    mut debug_mode := false
    mut show_summary := false

    mut positional := []string{}
    for i := 1; i < os.args.len; i++ {
        a := os.args[i]
        if a.starts_with('--lang=') {
            arg_lang = a.all_after('--lang=')
        } else if a.starts_with('--theme=') {
            arg_theme = a.all_after('--theme=')
        } else if a == '--no-auto-theme' {
            auto_theme = false
        } else if a == '--debug' {
            debug_mode = true
        } else if a == '--show-sum' {
            show_summary = true
        } else if a == '--list-themes' {
            themes.list_themes()
            return
        } else if a == '--list-langs' {
            list_languages()
            return
        } else if a == '--list' {
            list_colors(colors_map)
            return
        } else if a == '--help' || a == '-h' {
            print_usage()
            return
        } else if a.starts_with('--seed=') {
            seed_given = true
            seed_val = u64(a.all_after('--seed=').int())
        } else if !a.starts_with('-') {
            // Only add non-flag arguments to positional
            positional << a
        }
    }

    // Check if we're reading from pipe (stdin has data)
    // os.is_atty(0) returns 0 if it's a pipe, non-zero if it's a terminal
    is_pipe := os.is_atty(0) == 0

    // seed RNG
    if seed_given {
        // simple split to two u32
        seed1 := u32(seed_val & 0xffffffff)
        seed2 := u32(((seed_val >> 32) & 0xffffffff) ^ 0x9e3779b9)
        rand.seed([seed1, seed2])
    } else {
        now := time.now().unix()
        seed1 := u32(now & 0xffffffff)
        seed2 := u32(((now >> 32) & 0xffffffff) ^ 0x9e3779b9)
        rand.seed([seed1, seed2])
    }

    reset := colors_map['reset'] or { '\x1b[0m' }

    // prepare usable_codes for mix
    mut usable_codes := []string{}
    for k, v in colors_map {
        if k == 'reset' { continue }
        if k.starts_with('bg_') { continue }
        usable_codes << v
    }

    // If we're in a pipe with a specified language, process immediately
    if is_pipe && arg_lang != '' {
        // pick theme map
        mut theme_map := themes.get_theme(arg_theme, colors_map)
        
        debug_print(debug_mode, "Processing pipe with forced language: $arg_lang")
        debug_print_info(debug_mode, DebugInfo{
            mode: 'language_forced'
            filename: ''
            bytes_read: 0 // We don't know yet since we're streaming
            lines_processed: 0
            lang_detected: arg_lang
            lang_scores: {}
            theme_used: arg_theme
            input_source: 'pipe'
        })
        
        languages.process_stream_for_lang(arg_lang, theme_map, reset, debug_mode)
        
        if show_summary {
            print_summary(SummaryInfo{
                mode: 'language_forced'
                filename: ''
                input_source: 'pipe'
                bytes_processed: 0
                lines_processed: 0
                lang_detected: ''
                lang_forced: arg_lang
                theme_used: arg_theme
                processing_time: 0
                error_count: 0
            })
        }
        return
    }

    // If we're in a pipe but no language specified, try auto-detection from stdin
    if is_pipe && arg_lang == '' {
        start_time := time.now()
        sample_from_pipe := read_stdin_all()
        lines_count := sample_from_pipe.split_into_lines().len
        
        debug_print_sample(debug_mode, sample_from_pipe, 5)
        
        detected_lang := if auto_theme { languages.detect_language('', sample_from_pipe) } else { '' }
        
        // Get language scores for debug info
        mut lang_scores := map[string]int{}
        if auto_theme {
            lang_scores = languages.get_language_scores(sample_from_pipe)
        }
        
        // pick theme map
        mut theme_map := themes.get_theme(arg_theme, colors_map)

        if detected_lang != '' {
            debug_print_info(debug_mode, DebugInfo{
                mode: 'language_auto'
                filename: ''
                bytes_read: sample_from_pipe.len
                lines_processed: lines_count
                lang_detected: detected_lang
                lang_scores: lang_scores
                theme_used: arg_theme
                input_source: 'pipe'
            })
            
            languages.process_content(detected_lang, sample_from_pipe, theme_map, reset, debug_mode)
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: 'language_auto'
                    filename: ''
                    input_source: 'pipe'
                    bytes_processed: sample_from_pipe.len
                    lines_processed: lines_count
                    lang_detected: detected_lang
                    lang_forced: ''
                    theme_used: arg_theme
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        } else {
            debug_print_info(debug_mode, DebugInfo{
                mode: 'mix'
                filename: ''
                bytes_read: sample_from_pipe.len
                lines_processed: lines_count
                lang_detected: ''
                lang_scores: lang_scores
                theme_used: 'mix'
                input_source: 'pipe'
            })
            
            // Fallback to mix mode
            lines := sample_from_pipe.split_into_lines()
            for i, line in lines {
                colored := strings_colorize_mix_line(usable_codes, line, reset)
                if i == lines.len - 1 && line == '' {
                    print(colored)
                } else {
                    println(colored)
                }
            }
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: 'mix'
                    filename: ''
                    input_source: 'pipe'
                    bytes_processed: sample_from_pipe.len
                    lines_processed: lines_count
                    lang_detected: ''
                    lang_forced: ''
                    theme_used: 'mix'
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        }
    }

    // If no args and not a pipe, show help
    if positional.len == 0 && !is_pipe && arg_lang == '' && arg_theme == '' {
        print_usage()
        return
    }

    // Original logic for non-pipe cases continues here...
    mut mode := if positional.len > 0 { positional[0] } else { '' }

    // If mode looks like a theme name
    if mode == 'dark' || mode == 'light' || mode == 'mix' {
        // treat as theme selection; next positional may be filename or input text
        if arg_theme == '' {
            arg_theme = mode
        }
        // shift positional
        if positional.len > 1 {
            // use next as file/text
            positional = positional[1..].clone()
        } else {
            positional = []
        }
    }

    // handle hex/named color or mix as before
    // if first positional is 'mix' or theme mix
    if arg_theme == 'mix' || mode.to_lower() == 'mix' {
        // if there's a filename or text following, print once; else stream stdin
        if positional.len > 0 {
            // if looks like filename and file exists, read file and process as mix per-line
            if os.exists(positional[0]) {
                // stream file
                start_time := time.now()
                fcontent := os.read_file(positional[0]) or { 
                    if positional.len > 0 {
                        print(strings_colorize_mix_line(usable_codes, positional.join(' '), reset))
                    }
                    return 
                }
                lines_count := fcontent.split_into_lines().len
                // simple: color each line with mix via split lines
                for line in fcontent.split_into_lines() {
                    print(strings_colorize_mix_line(usable_codes, line, reset))
                    println('')
                }
                
                if show_summary {
                    processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                    print_summary(SummaryInfo{
                        mode: 'mix'
                        filename: positional[0]
                        input_source: 'file'
                        bytes_processed: fcontent.len
                        lines_processed: lines_count
                        lang_detected: ''
                        lang_forced: ''
                        theme_used: 'mix'
                        processing_time: processing_time
                        error_count: 0
                    })
                }
                return
            } else {
                // treat as literal text
                start_time := time.now()
                text := positional.join(' ')
                print(strings_colorize_mix_line(usable_codes, text, reset))
                
                if show_summary {
                    processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                    print_summary(SummaryInfo{
                        mode: 'mix'
                        filename: ''
                        input_source: 'args'
                        bytes_processed: text.len
                        lines_processed: 1
                        lang_detected: ''
                        lang_forced: ''
                        theme_used: 'mix'
                        processing_time: processing_time
                        error_count: 0
                    })
                }
                return
            }
        }
        // streaming mix from stdin
        start_time := time.now()
        print_mix_stream(usable_codes, reset)
        
        if show_summary {
            processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
            print_summary(SummaryInfo{
                mode: 'mix'
                filename: ''
                input_source: 'stdin'
                bytes_processed: 0
                lines_processed: 0
                lang_detected: ''
                lang_forced: ''
                theme_used: 'mix'
                processing_time: processing_time
                error_count: 0
            })
        }
        return
    }

    // If mode is a color spec (named or hex), and there is text (positional), print colored text
    color_prefix := parse_color_spec(mode.to_lower(), colors_map)
    if color_prefix != '' {
        // consume rest as text or file
        if positional.len > 1 {
            start_time := time.now()
            text := positional[1..].join(' ')
            // if it's a filename and exists, read file
            if positional[1].len > 0 && os.exists(positional[1]) {
                // read file and print entire content colored
                content := os.read_file(positional[1]) or { text }
                lines_count := content.split_into_lines().len
                print_colored(color_prefix, content, reset)
                
                if show_summary {
                    processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                    print_summary(SummaryInfo{
                        mode: 'color'
                        filename: positional[1]
                        input_source: 'file'
                        bytes_processed: content.len
                        lines_processed: lines_count
                        lang_detected: ''
                        lang_forced: ''
                        theme_used: 'color'
                        processing_time: processing_time
                        error_count: 0
                    })
                }
                return
            }
            print_colored(color_prefix, text, reset)
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: 'color'
                    filename: ''
                    input_source: 'args'
                    bytes_processed: text.len
                    lines_processed: 1
                    lang_detected: ''
                    lang_forced: ''
                    theme_used: 'color'
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        } else if positional.len == 1 {
            // no text: read stdin
            start_time := time.now()
            txt := read_stdin_all()
            lines_count := txt.split_into_lines().len
            print_colored(color_prefix, txt, reset)
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: 'color'
                    filename: ''
                    input_source: 'stdin'
                    bytes_processed: txt.len
                    lines_processed: lines_count
                    lang_detected: ''
                    lang_forced: ''
                    theme_used: 'color'
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        }
    }

    // At this point, try to detect language and apply theme-based coloring
    // Determine input source: filename (positional[0]) or stdin stream
    mut filename := ''
    mut sample := ''

    if positional.len > 0 && os.exists(positional[0]) {
        filename = positional[0]
        // sample first few KB of file
        sample = os.read_file(filename) or { '' }
        if sample.len > 4096 {
            sample = sample[0..4096]
        }
        
        debug_print(debug_mode, "Processing file: $filename")
        debug_print_sample(debug_mode, sample, 5)
    } else {
        // sample stdin non-destructively
        if arg_lang == '' && auto_theme {
            full := read_stdin_all()
            sample = if full.len > 4096 { full[0..4096] } else { full }
        }
    }

    lang := if arg_lang != '' { arg_lang } else { if auto_theme { languages.detect_language(filename, sample) } else { '' } }

    // Get language scores for debug info
    mut lang_scores := map[string]int{}
    if auto_theme {
        lang_scores = languages.get_language_scores(sample)
    }

    // pick theme map
    mut theme_map := themes.get_theme(arg_theme, colors_map)

    // If language detected and supported, process accordingly
    if lang != '' {
        start_time := time.now()
        
        if filename != '' {
            // Process file
            content := os.read_file(filename) or { '' }
            lines_count := content.split_into_lines().len
            
            languages.process_content(lang, content, theme_map, reset, debug_mode)
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: if arg_lang != '' { 'language_forced' } else { 'language_auto' }
                    filename: filename
                    input_source: 'file'
                    bytes_processed: content.len
                    lines_processed: lines_count
                    lang_detected: if arg_lang != '' { '' } else { lang }
                    lang_forced: if arg_lang != '' { arg_lang } else { '' }
                    theme_used: arg_theme
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        } else if sample.len > 0 {
            // Process sample content
            lines_count := sample.split_into_lines().len
            languages.process_content(lang, sample, theme_map, reset, debug_mode)
            
            if show_summary {
                processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
                print_summary(SummaryInfo{
                    mode: if arg_lang != '' { 'language_forced' } else { 'language_auto' }
                    filename: ''
                    input_source: 'stdin'
                    bytes_processed: sample.len
                    lines_processed: lines_count
                    lang_detected: if arg_lang != '' { '' } else { lang }
                    lang_forced: if arg_lang != '' { arg_lang } else { '' }
                    theme_used: arg_theme
                    processing_time: processing_time
                    error_count: 0
                })
            }
            return
        } else {
            // Stream from stdin - we can't get accurate counts here
            languages.process_stream_for_lang(lang, theme_map, reset, debug_mode)
            
            if show_summary {
                print_summary(SummaryInfo{
                    mode: if arg_lang != '' { 'language_forced' } else { 'language_auto' }
                    filename: ''
                    input_source: 'stream'
                    bytes_processed: 0  // Unknown for streams
                    lines_processed: 0  // Unknown for streams
                    lang_detected: if arg_lang != '' { '' } else { lang }
                    lang_forced: if arg_lang != '' { arg_lang } else { '' }
                    theme_used: arg_theme
                    processing_time: 0  // We didn't measure streaming
                    error_count: 0
                })
            }
            return
        }
    }

    // Fallback: unknown language -> mix
    start_time := time.now()
    
    debug_print(debug_mode, "No supported language detected, using mix mode")
    print_mix_stream(usable_codes, reset)
    
    if show_summary {
        processing_time := time.now().unix_time_milli() - start_time.unix_time_milli()
        print_summary(SummaryInfo{
            mode: 'mix'
            filename: filename
            input_source: if filename != '' { 'file' } else { 'stdin' }
            bytes_processed: sample.len
            lines_processed: sample.split_into_lines().len
            lang_detected: ''
            lang_forced: ''
            theme_used: 'mix'
            processing_time: processing_time
            error_count: 0
        })
    }
}