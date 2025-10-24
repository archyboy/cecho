module languages

import os
import strings
import rand
import python
import vlang
import themes

// Public functions
pub fn detect_language(filename string, sample string) string {
    // First try filename extension
    if filename.len > 0 && filename.contains('.') {
        ext := os.file_ext(filename)
        lang := ext_to_lang(ext)
        if lang != '' {
            return lang
        }
    }
    
    // Then try content-based detection
    return detect_language_from_content(sample)
}

pub fn process_stream_for_lang(lang string, theme map[string]string, reset string, debug_mode bool) {
    if debug_mode {
        eprintln('DEBUG: Starting streaming processing for language: $lang')
    }
    
    match lang {
        'python' {
            python.process_stream_python(theme, reset, debug_mode)
        }
        'v' {
            vlang.process_stream_v(theme, reset, debug_mode)
        }
        else {
            if debug_mode {
                eprintln('DEBUG: Unknown language $lang, falling back to mix mode')
            }
            // Fallback to mix mode
            colors_map := themes.color_code_map()
            mut usable_codes := []string{}
            for k, v in colors_map {
                if k == 'reset' { continue }
                if k.starts_with('bg_') { continue }
                usable_codes << v
            }
            print_mix_stream(usable_codes, reset)
        }
    }
}

pub fn process_content(lang string, content string, theme map[string]string, reset string, debug_mode bool) {
    match lang {
        'python' {
            mut lx := python.new_pylexer()
            for line in content.split_into_lines() {
                toks := python.lex_line_python(mut lx, line)
                colored := colorize_tokens_line(toks, theme, reset)
                println(colored)
            }
        }
        'v' {
            mut lx := vlang.new_vlexer()
            for line in content.split_into_lines() {
                toks := vlang.lex_line_v(mut lx, line)
                colored := colorize_tokens_line(toks, theme, reset)
                println(colored)
            }
        }
        else {
            // Unknown language - shouldn't happen as we fallback to mix in main
        }
    }
}

pub fn get_supported_languages() []string {
    return ['python', 'v']
}

// get_language_scores returns the detection scores for all languages
pub fn get_language_scores(sample string) map[string]int {
    mut scores := map[string]int{}
    
    // Get scores from all language detectors
    scores['python'] = python.detect_python(sample)
    scores['v'] = vlang.detect_v(sample)
    
    return scores
}

// Private functions
fn ext_to_lang(ext string) string {
    match ext {
        '.py', '.pyw' { return 'python' }
        '.v' { return 'v' }
        '.js' { return 'javascript' }
        '.ts' { return 'typescript' }
        '.go' { return 'go' }
        '.rs' { return 'rust' }
        '.c', '.h', '.cpp', '.cc', '.cxx' { return 'c' }
        '.java' { return 'java' }
        '.rb' { return 'ruby' }
        '.sh', '.bash' { return 'bash' }
        else { return '' }
    }
}

fn detect_language_from_content(sample string) string {
    mut scores := map[string]int{}
    
    // Get scores from all language detectors
    scores['python'] = python.detect_python(sample)
    scores['v'] = vlang.detect_v(sample)
    
    // Find the best score
    mut best_lang := ''
    mut best_score := 0
    
    for lang, score in scores {
        if score > best_score {
            best_score = score
            best_lang = lang
        }
    }
    
    // Only return if we have reasonable confidence
    if best_score >= 2 {
        return best_lang
    }
    
    return ''
}

fn colorize_tokens_line(tokens []map[string]string, theme map[string]string, reset string) string {
    mut sb := strings.new_builder(0)
    for t in tokens {
        typ := t['type']
        txt := t['text']
        col := theme[typ] or { theme['plain'] or { reset } }
        sb.write_string('${col}${txt}${reset}')
    }
    return sb.str()
}

fn print_mix_stream(colors []string, reset string) {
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