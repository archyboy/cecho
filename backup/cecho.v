// cecho.v
// cecho with named colors, mix, stdin support, hex (#RRGGBB) foreground,
// streaming, and simple syntax-themed coloring for detected languages (Python, V).
//
// Usage examples:
//   cecho #ff8800 Hello
//   cecho red:bg_blue "Text"
//   echo "hi  there" | cecho #00ff00
//   cat big.txt | cecho mix
//   cecho --lang=python --theme=dark myfile.py
//   cat script.py | cecho --auto-theme
//   cecho --lang=v myfile.v

import os
import rand
import time
import strings

// ######### COLOR_CODE_MAP( ) ##########
fn color_code_map() map[string]string {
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

// ######### THEMES (token_type -> ANSI code) ##########
fn dark_code_theme(colors_map map[string]string) map[string]string {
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

fn light_code_theme(colors_map map[string]string) map[string]string {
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
	println('  --seed=N         Use numeric seed for deterministic coloring')
	println('Examples:')
	println('  cecho red Hello')
	println('  cecho #ff8800 Hello')
	println('  cecho #ff8800:bg_blue "fg hex + background name"')
	println('  echo "hi  there" | cecho blue')
	println('  cat big.txt | cecho mix')
	println('  cecho --lang=python --theme=dark myfile.py')
	println('  cecho --lang=v myfile.v')
}

// ######### LIST_COLORS( map_col ) ##########
fn list_colors(map_col map[string]string) {
	mut keys := map_col.keys()
	keys = keys.filter(it != 'reset')
	keys.sort()
	println('Available colors: ${keys.join(", ")}')
	println('You can also use hex codes like #RRGGBB for foreground.')
}

// ######### LIST_THEMES ##########
fn list_themes() {
	println('Available themes: dark, light, mix')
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

// ######### SIMPLE PYTHON LEXER (streaming, stateful) ##########
// Token types: keyword, string, comment, number, ident, punct, plain
struct PyLexer {
mut:
	in_triple   bool   // inside triple-quoted string
	triple_delim u8  // `"` or `'`
}

fn new_pylexer() PyLexer {
	return PyLexer{}
}

fn is_ident_start(ch u8) bool {
	return (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || ch == `_`
}

fn is_ident_part(ch u8) bool {
	return is_ident_start(ch) || (ch >= `0` && ch <= `9`)
}

fn is_digit(ch u8) bool {
	return ch >= `0` && ch <= `9`
}

// small Python keyword set
fn python_keywords() []string {
	return [
		'False', 'await', 'else', 'import', 'pass', 'None', 'break', 'except', 'in', 'raise',
		'True', 'class', 'finally', 'is', 'return', 'and', 'continue', 'for', 'lambda',
		'try', 'as', 'def', 'from', 'nonlocal', 'while', 'assert', 'del', 'global', 'not',
		'with', 'async', 'elif', 'if', 'or', 'yield', 'print' // include print for py2 hint
	]
}

// ######### LEX_LINE_PYTHON(lexer, line) ##########
// Returns list of (text, token_type) for a single line.
// Maintains lexer.in_triple and lexer.triple_delim across lines.
fn lex_line_python(mut lx PyLexer, line string) []map[string]string {
	mut out := []map[string]string{}
	bytes := line.bytes()
	mut i := 0
	kw_list := python_keywords()
	mut kw := map[string]bool{}
	for k in kw_list {
		kw[k] = true
	}
	
	for i < bytes.len {
		ch := bytes[i]
		// handle triple-quoted string continuation
		if lx.in_triple {
			// seek until matching triple delimiter sequence found
			start := i
			for i < bytes.len {
				if bytes[i] == lx.triple_delim {
					// potential triple end
					if i + 2 < bytes.len && bytes[i+1] == lx.triple_delim && bytes[i+2] == lx.triple_delim {
						// include up to i+3
						i += 3
						lx.in_triple = false
						out << {'text': bytes[start..i].bytestr(), 'type': 'string'}
						break
					} else {
						i++
					}
				} else {
					i++
				}
			}
			// if ended without closing triple, emit rest as string and stay in_triple
			if lx.in_triple {
				out << {'text': bytes[start..].bytestr(), 'type': 'string'}
				i = bytes.len
			}
			continue
		}

		// whitespace
		if ch == ` ` || ch == `\t` || ch == `\r` {
			start := i
			for i < bytes.len && (bytes[i] == ` ` || bytes[i] == `\t` || bytes[i] == `\r`) {
				i++
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'plain'}
			continue
		}

		// comment
		if ch == `#` {
			// rest of line is comment
			out << {'text': bytes[i..].bytestr(), 'type': 'comment'}
			i = bytes.len
			continue
		}

		// strings (single/double, or triple)
		if ch == `"` || ch == `'` {
			// check triple
			if i + 2 < bytes.len && bytes[i+1] == ch && bytes[i+2] == ch {
				// triple-quoted start
				delim := ch
				start := i
				i += 3
				// seek end of triple in this line
				mut closed := false
				for i < bytes.len {
					if bytes[i] == delim && i + 2 < bytes.len && bytes[i+1] == delim && bytes[i+2] == delim {
						i += 3
						closed = true
						break
					}
					i++
				}
				if closed {
					out << {'text': bytes[start..i].bytestr(), 'type': 'string'}
				} else {
					// unterminated triple: mark in_triple and emit rest as string
					lx.in_triple = true
					lx.triple_delim = delim
					out << {'text': bytes[start..].bytestr(), 'type': 'string'}
					i = bytes.len
				}
				continue
			}

			// single-line string, support escapes
			start := i
			quote := ch
			i++ // consume opening quote
			for i < bytes.len {
				if bytes[i] == `\\` {
					// skip escaped char
					i += 2
				} else if bytes[i] == quote {
					i++
					break
				} else {
					i++
				}
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'string'}
			continue
		}

		// numbers (simple)
		if is_digit(ch) {
			start := i
			for i < bytes.len && (is_digit(bytes[i]) || bytes[i] == `.`) {
				i++
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'number'}
			continue
		}

		// identifiers / keywords
		if is_ident_start(ch) {
			start := i
			for i < bytes.len && is_ident_part(bytes[i]) {
				i++
			}
			token := bytes[start..i].bytestr()
			if token in kw {
				out << {'text': token, 'type': 'keyword'}
			} else {
				out << {'text': token, 'type': 'ident'}
			}
			continue
		}

		// punctuation / operators (single char)
		// treat as punct
		out << {'text': ch.ascii_str(), 'type': 'punct'}
		i++
	}

	return out
}

// ######### SIMPLE V LEXER ##########
// Token types: keyword, string, comment, number, type, function, constant, punct, ident, plain
struct VLexer {
mut:
	in_comment bool // inside multi-line comment
}

fn new_vlexer() VLexer {
	return VLexer{}
}

// V language keywords
fn v_keywords() []string {
	return [
		'fn', 'module', 'import', 'struct', 'interface', 'enum', 'union', 
		'pub', 'mut', 'const', 'static', 'unsafe', 'volatile', 
		'if', 'else', 'for', 'in', 'match', 'select', 
		'go', 'defer', 'return', 'break', 'continue', 
		'as', 'is', 'in', 'or', 'lock', 'rlock',
		'type', 'typeof', 'sizeof', 'offsetof'
	]
}

// V types
fn v_types() []string {
	return [
		'string', 'int', 'i8', 'i16', 'i32', 'i64', 'u8', 'u16', 'u32', 'u64',
		'f32', 'f64', 'bool', 'byte', 'rune', 'void', 'char', 'short', 'long',
		'float', 'double', 'size_t', 'usize', 'isize'
	]
}

// V built-in functions and constants
fn v_builtins() []string {
	return [
		'println', 'print', 'eprintln', 'eprint', 'exit', 'panic', 'error',
		'malloc', 'free', 'sizeof', 'offsetof', 'typeof', 'isreftype',
		'true', 'false', 'none', 'main'
	]
}

// ######### LEX_LINE_V(lexer, line) ##########
fn lex_line_v(mut lx VLexer, line string) []map[string]string {
	mut out := []map[string]string{}
	bytes := line.bytes()
	mut i := 0
	
	// Create keyword/type/builtin maps
	kw_list := v_keywords()
	types_list := v_types()
	builtins_list := v_builtins()
	
	mut kw_map := map[string]bool{}
	mut types_map := map[string]bool{}
	mut builtins_map := map[string]bool{}
	
	for k in kw_list { kw_map[k] = true }
	for t in types_list { types_map[t] = true }
	for b in builtins_list { builtins_map[b] = true }
	
	for i < bytes.len {
		ch := bytes[i]
		
		// Handle multi-line comments
		if lx.in_comment {
			start := i
			for i < bytes.len {
				if bytes[i] == `*` && i+1 < bytes.len && bytes[i+1] == `/` {
					i += 2
					lx.in_comment = false
					break
				}
				i++
			}
			if lx.in_comment {
				// Still in comment, consume rest of line
				out << {'text': bytes[start..].bytestr(), 'type': 'comment'}
				i = bytes.len
			} else {
				out << {'text': bytes[start..i].bytestr(), 'type': 'comment'}
			}
			continue
		}

		// whitespace
		if ch == ` ` || ch == `\t` || ch == `\r` {
			start := i
			for i < bytes.len && (bytes[i] == ` ` || bytes[i] == `\t` || bytes[i] == `\r`) {
				i++
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'plain'}
			continue
		}

		// single line comment
		if ch == `/` && i+1 < bytes.len && bytes[i+1] == `/` {
			// rest of line is comment
			out << {'text': bytes[i..].bytestr(), 'type': 'comment'}
			i = bytes.len
			continue
		}

		// multi-line comment start
		if ch == `/` && i+1 < bytes.len && bytes[i+1] == `*` {
			start := i
			i += 2
			// seek end of comment in this line
			mut closed := false
			for i < bytes.len {
				if bytes[i] == `*` && i+1 < bytes.len && bytes[i+1] == `/` {
					i += 2
					closed = true
					break
				}
				i++
			}
			if closed {
				out << {'text': bytes[start..i].bytestr(), 'type': 'comment'}
			} else {
				// unterminated comment: mark in_comment and emit rest as comment
				lx.in_comment = true
				out << {'text': bytes[start..].bytestr(), 'type': 'comment'}
				i = bytes.len
			}
			continue
		}

		// strings
		if ch == `"` || ch == `'` {
			start := i
			quote := ch
			i++ // consume opening quote
			for i < bytes.len {
				if bytes[i] == `\\` {
					// skip escaped char
					i += 2
				} else if bytes[i] == quote {
					i++
					break
				} else {
					i++
				}
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'string'}
			continue
		}

		// raw strings (backticks)
		if ch == `\`` {
			start := i
			i++ // consume opening backtick
			for i < bytes.len && bytes[i] != `\`` {
				i++
			}
			if i < bytes.len && bytes[i] == `\`` {
				i++ // consume closing backtick
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'string'}
			continue
		}

		// numbers (simple - integers and floats)
		if is_digit(ch) {
			start := i
			// Allow digits, decimal points, and hex (0x)
			for i < bytes.len && (is_digit(bytes[i]) || bytes[i] == `.` || bytes[i] == `x` || bytes[i] == `X` || 
			                     (bytes[i] >= `a` && bytes[i] <= `f`) || (bytes[i] >= `A` && bytes[i] <= `F`)) {
				i++
			}
			out << {'text': bytes[start..i].bytestr(), 'type': 'number'}
			continue
		}

		// identifiers / keywords / types / builtins
		if is_ident_start(ch) {
			start := i
			for i < bytes.len && is_ident_part(bytes[i]) {
				i++
			}
			token := bytes[start..i].bytestr()
			
			if token in kw_map {
				out << {'text': token, 'type': 'keyword'}
			} else if token in types_map {
				out << {'text': token, 'type': 'type'}
			} else if token in builtins_map {
				out << {'text': token, 'type': 'function'}
			} else {
				// Check if it's a function call (followed by paren)
				if i < bytes.len && bytes[i] == `(` {
					out << {'text': token, 'type': 'function'}
				} else {
					out << {'text': token, 'type': 'ident'}
				}
			}
			continue
		}

		// punctuation / operators
		out << {'text': ch.ascii_str(), 'type': 'punct'}
		i++
	}

	return out
}

// ######### COLORIZE_TOKENS_LINE( tokens, theme, reset ) ##########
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

// ######### LANGUAGE DETECTION ##########
fn ext_to_lang(ext string) string {
	match ext {
		'.py' { return 'python' }
		'.pyw' { return 'python' }
		'.sh' { return 'bash' }
		'.bash' { return 'bash' }
		'.js' { return 'javascript' }
		'.ts' { return 'typescript' }
		'.go' { return 'go' }
		'.rs' { return 'rust' }
		'.c', '.h', '.cpp', '.cc', '.cxx' { return 'c' }
		'.java' { return 'java' }
		'.rb' { return 'ruby' }
		'.v' { return 'v' } // Add V language support
		else { return '' }
	}
}

// Try detect from filename, shebang (first line), or sample text.
fn detect_language(filename string, sample string) string {
    // from filename ext
    if filename.len > 0 && filename.contains('.') {
        ext := os.file_ext(filename)
        lang := ext_to_lang(ext)
        if lang != '' {
            return lang
        }
    }

    // from shebang in sample
    lines := sample.split_into_lines()
    if lines.len > 0 {
        first := lines[0].trim_space()
        if first.starts_with('#!') {
            if first.contains('python') {
                return 'python'
            }
            if first.contains('bash') || first.contains('sh') {
                return 'bash'
            }
            if first.contains('node') {
                return 'javascript'
            }
        }
    }

    // Enhanced V language detection
    mut v_score := 0
    mut python_score := 0
    mut go_score := 0
    
    // Filter out comments and empty lines to focus on code
    mut code_lines := []string{}
    for line in sample.split_into_lines() {
        trimmed := line.trim_space()
        if !trimmed.starts_with('//') && trimmed != '' && !trimmed.starts_with('/*') {
            code_lines << trimmed
        }
    }
    
    // Analyze the actual code content
    code_sample := code_lines.join(' ')
    
    // V-specific patterns that are VERY unlikely in Python
    v_exclusive_patterns := [
        'fn ',
        ':=',
        '[]string{',
        '[]int{',
        'map[string]',
        'pub ',
        'mut ',
        'module ',
        'struct ',
        'interface ',
        'or {',
        '}!',
        '?.'
    ]
    
    // Python-specific patterns
    python_exclusive_patterns := [
        'def ',
        'class ',
        'import ',
        'from ',
        'lambda ',
        'self.',
        '__init__',
        'print(',
        'if __name__'
    ]
    
    // Score V patterns
    for pattern in v_exclusive_patterns {
        count := code_sample.count(pattern)
        if count > 0 {
            v_score += 2
            // Extra points for multiple occurrences
            if count > 1 {
                v_score += count
            }
        }
    }
    
    // Score Python patterns
    for pattern in python_exclusive_patterns {
        count := code_sample.count(pattern)
        if count > 0 {
            python_score += 2
            if count > 1 {
                python_score += count
            }
        }
    }
    
    // Special case: V imports vs Python imports
    if code_sample.contains('import ') {
        // Check if it's V-style imports (multiple on one line or specific modules)
        if code_sample.contains('import os') || code_sample.contains('import strings') || 
           code_sample.contains('import rand') || code_sample.contains('import time') {
            v_score += 2
        } else {
            python_score += 1
        }
    }

    // Check for V function patterns more specifically
    if code_sample.count('fn ') > 0 {
        v_score += 3  // Strong indicator of V
    }
    
    // Check for Python function patterns
    if code_sample.count('def ') > 0 {
        python_score += 3  // Strong indicator of Python
    }

    // DEBUG: Print detection details
    println("DEBUG: v_score=$v_score, python_score=$python_score, go_score=$go_score")
    if code_lines.len > 0 {
        println("DEBUG: Code lines found: ${code_lines.len}")
        if code_lines.len > 3 {
            println("DEBUG: First 3 code lines:")
            for i in 0..3 {
                println("  '${code_lines[i]}'")
            }
        }
    }

    // Return language with highest score - V wins ties since we're looking for V code
    if v_score >= 2 && v_score >= python_score {
        return 'v'
    }
    if python_score >= 3 {
        return 'python'
    }
    if go_score >= 3 {
        return 'go'
    }

    return ''
}

// ######### PROCESS STREAM FOR LANGUAGE ##########
fn process_stream_for_lang(lang string, theme map[string]string, reset string) {
	// Handle different languages
	match lang {
		'python' {
			// For python: streaming lexer with state across lines
			mut lx := new_pylexer()
			mut reader := os.stdin()
			buf_size := 4096
			mut buf := []u8{len: buf_size}
			mut partial := []u8{}
			for {
				n := reader.read(mut buf) or { 0 }
				if n == 0 {
					// EOF: if partial remains, lex it as final line (no trailing newline)
					if partial.len > 0 {
						line := partial.bytestr()
						toks := lex_line_python(mut lx, line)
						colored := colorize_tokens_line(toks, theme, reset)
						print(colored)
					}
					break
				}
				mut i := 0
				for i < n {
					b := buf[i]
					if b == u8(`\n`) {
						line := partial.bytestr()
						toks := lex_line_python(mut lx, line)
						colored := colorize_tokens_line(toks, theme, reset)
						println(colored)
						partial = []u8{}
					} else {
						partial << b
					}
					i++
				}
			}
		}
		'v' {
			// For V: streaming lexer with state across lines
			mut lx := new_vlexer()
			mut reader := os.stdin()
			buf_size := 4096
			mut buf := []u8{len: buf_size}
			mut partial := []u8{}
			for {
				n := reader.read(mut buf) or { 0 }
				if n == 0 {
					// EOF: if partial remains, lex it as final line (no trailing newline)
					if partial.len > 0 {
						line := partial.bytestr()
						toks := lex_line_v(mut lx, line)
						colored := colorize_tokens_line(toks, theme, reset)
						print(colored)
					}
					break
				}
				mut i := 0
				for i < n {
					b := buf[i]
					if b == u8(`\n`) {
						line := partial.bytestr()
						toks := lex_line_v(mut lx, line)
						colored := colorize_tokens_line(toks, theme, reset)
						println(colored)
						partial = []u8{}
					} else {
						partial << b
					}
					i++
				}
			}
		}
		else {
			// fallback: stream with mix coloring
			colors_map := color_code_map()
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

// helper: used earlier in color branch when reading file failed
fn positions_print_fallback(pos []string, usable_codes []string, reset string) {
	if pos.len > 0 {
		print(strings_colorize_mix_line(usable_codes, pos.join(' '), reset))
	}
}

// ######### MAIN ##########
fn main() {
	colors_map := color_code_map()

	// basic arg parsing for flags (simple)
	mut arg_lang := ''
	mut arg_theme := ''
	mut auto_theme := true
	mut seed_given := false
	mut seed_val := u64(0)

	mut positional := []string{}
	for i := 1; i < os.args.len; i++ {
		a := os.args[i]
		if a.starts_with('--lang=') {
			arg_lang = a.all_after('--lang=')
		} else if a.starts_with('--theme=') {
			arg_theme = a.all_after('--theme=')
		} else if a == '--no-auto-theme' {
			auto_theme = false
		} else if a == '--list-themes' {
			list_themes()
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

// If we're in a pipe but no language specified, try auto-detection from stdin
if is_pipe && arg_lang == '' {
    sample_from_pipe := read_stdin_all()
    println("DEBUG: Read ${sample_from_pipe.len} bytes from stdin")
    
    detected_lang := if auto_theme { detect_language('', sample_from_pipe) } else { '' }
    
    // pick theme map
    mut theme_map := map[string]string{}
    if arg_theme == '' { arg_theme = 'dark' }
    if arg_theme == 'dark' {
        theme_map = dark_code_theme(colors_map)
    } else if arg_theme == 'light' {
        theme_map = light_code_theme(colors_map)
    } else {
        theme_map = dark_code_theme(colors_map)
    }

    if detected_lang == 'v' {
        println("DEBUG: Processing as V language")
        mut lx := new_vlexer()
        lines := sample_from_pipe.split_into_lines()
        println("DEBUG: Found ${lines.len} lines to process")
        
        for i, line in lines {
            toks := lex_line_v(mut lx, line)
            colored := colorize_tokens_line(toks, theme_map, reset)
            if i == lines.len - 1 && line == '' {
                // Don't print newline for last empty line
                print(colored)
            } else {
                println(colored)
            }
        }
        return
    } else if detected_lang == 'python' {
        println("DEBUG: Processing as Python language")
        mut lx := new_pylexer()
        lines := sample_from_pipe.split_into_lines()
        for i, line in lines {
            toks := lex_line_python(mut lx, line)
            colored := colorize_tokens_line(toks, theme_map, reset)
            if i == lines.len - 1 && line == '' {
                print(colored)
            } else {
                println(colored)
            }
        }
        return
    } else {
        println("DEBUG: Falling back to mix mode")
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
				fcontent := os.read_file(positional[0]) or { positions_print_fallback(positional, usable_codes, reset) return }
				// simple: color each line with mix via split lines
				for line in fcontent.split_into_lines() {
					print(strings_colorize_mix_line(usable_codes, line, reset))
					println('')
				}
				return
			} else {
				// treat as literal text
				print(strings_colorize_mix_line(usable_codes, positional.join(' '), reset))
				return
			}
		}
		// streaming mix from stdin
		print_mix_stream(usable_codes, reset)
		return
	}

	// If mode is a color spec (named or hex), and there is text (positional), print colored text
	color_prefix := parse_color_spec(mode.to_lower(), colors_map)
	if color_prefix != '' {
		// consume rest as text or file
		if positional.len > 1 {
			text := positional[1..].join(' ')
			// if it's a filename and exists, read file
			if positional[1].len > 0 && os.exists(positional[1]) {
				// read file and print entire content colored
				content := os.read_file(positional[1]) or { text }
				print_colored(color_prefix, content, reset)
				return
			}
			print_colored(color_prefix, text, reset)
			return
		} else if positional.len == 1 {
			// no text: read stdin
			txt := read_stdin_all()
			print_colored(color_prefix, txt, reset)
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
	} else {
		// sample stdin non-destructively: attempt to read all if piped (we'll stream instead)
		// For simplicity, if reading from stdin we won't have filename; try to read a small sample then re-open stdin not possible;
		// Instead we'll read up to first 8KB from stdin and then process the rest from stdin stream — but stdin can't be rewound.
		// Therefore require --lang when piping if user wants language; otherwise fallback to mix.
		if arg_lang == '' && auto_theme {
			// peek up to first 4KB
			// We choose to read all stdin into memory in this branch to detect language (only when no filename).
			// Warning: this consumes stdin; for large streams user should pass --lang.
			full := read_stdin_all()
			sample = if full.len > 4096 { full[0..4096] } else { full }
			// store full into a temp to later process: we'll process from the variable rather than stdin stream.
			// If the user provided --theme and wants file processing, we'll handle below.
			// To keep streaming semantics, if large input detected and no --lang, fallback to mix_stream.
			if sample.len == 0 {
				// nothing on stdin
			} else {
				// set filename empty but sample present
			}
			// set full input into a pseudo-file by writing to a temp file could be done, but avoid for simplicity.
			// We'll detect language from sample and then color sample only (not ideal), so recommend --lang for piping large files.
		}
	}

	lang := if arg_lang != '' { arg_lang } else { if auto_theme { detect_language(filename, sample) } else { '' } }

	// pick theme map
	mut theme_map := map[string]string{}
	if arg_theme == '' {
		// default theme
		arg_theme = 'dark'
	}
	if arg_theme == 'dark' {
		theme_map = dark_code_theme(colors_map)
	} else if arg_theme == 'light' {
		theme_map = light_code_theme(colors_map)
	} else {
		// unknown theme -> fallback to dark
		theme_map = dark_code_theme(colors_map)
	}

	// If language detected and supported, process accordingly
	match lang {
		'python' {
			// If filename provided, stream the file rather than stdin
			if filename != '' {
				// open file and stream through lexer
				// simple implementation: read file content then lex lines
				content := os.read_file(filename) or { '' }
				mut lx := new_pylexer()
				for line in content.split_into_lines() {
					toks := lex_line_python(mut lx, line)
					colored := colorize_tokens_line(toks, theme_map, reset)
					println(colored)
				}
				// if file didn't end with newline, os.read_file returns as-is; nothing further
				return
			}

			// Else if we had sample from stdin read earlier, we already consumed stdin (see note). If sample non-empty and large, lex sample.
			if sample.len > 0 {
				mut lx := new_pylexer()
				for line in sample.split_into_lines() {
					toks := lex_line_python(mut lx, line)
					colored := colorize_tokens_line(toks, theme_map, reset)
					println(colored)
				}
				return
			}

			// Finally, stream actual stdin via streaming lexer
			process_stream_for_lang('python', theme_map, reset)
			return
		}
		'v' {
			// If filename provided, stream the file rather than stdin
			if filename != '' {
				// open file and stream through lexer
				content := os.read_file(filename) or { '' }
				mut lx := new_vlexer()
				for line in content.split_into_lines() {
					toks := lex_line_v(mut lx, line)
					colored := colorize_tokens_line(toks, theme_map, reset)
					println(colored)
				}
				return
			}

			// Else if we had sample from stdin read earlier
			if sample.len > 0 {
				mut lx := new_vlexer()
				for line in sample.split_into_lines() {
					toks := lex_line_v(mut lx, line)
					colored := colorize_tokens_line(toks, theme_map, reset)
					println(colored)
				}
				return
			}

			// Finally, stream actual stdin via streaming lexer
			process_stream_for_lang('v', theme_map, reset)
			return
		}
		else {
			// Fallback: unknown language -> mix
			print_mix_stream(usable_codes, reset)
		}
	}
}