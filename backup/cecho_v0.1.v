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

// ######### PRINT_USAGE( ) ##########
fn print_usage() {
	println('Usage: cecho [COLOR|mix] your text...')
	println('COLOR can be a named color, a hex #RRGGBB, or combined like fg:bg_name')
	println('Options:')
	println('  --list    Show available colors')
	println('  --help    Show this help')
	println('Examples:')
	println('  cecho red Hello')
	println('  cecho #ff8800 Hello')
	println('  cecho #ff8800:bg_blue "fg hex + background name"')
	println('  echo "hi  there" | cecho blue')
	println('  cat big.txt | cecho mix')
}

// ######### LIST_COLORS( map_col ) ##########
fn list_colors(map_col map[string]string) {
	mut keys := map_col.keys()
	keys = keys.filter(it != 'reset')
	keys.sort()
	println('Available colors: ${keys.join(", ")}')
	println('You can also use hex codes like #RRGGBB for foreground.')
}

// ######### PRINT_COLORED( code, text, reset ) ##########
fn print_colored(code string, text string, reset string) {
	print('${code}${text}${reset}')
}

// ######### STRINGS_COLORIZE_MIX_LINE( colors, line, reset ) ##########
fn strings_colorize_mix_line(colors []string, line string, reset string) string {
	// Preserve spaces exactly; color each contiguous non-space substring (word).
	mut sb := strings.new_builder(line.len + 32)
	mut i := 0
	for i < line.len {
		c := line[i]
		if c.is_space() {
			// copy all contiguous whitespace as-is
			start := i
			for i < line.len && line[i].is_space() {
				i++
			}
			sb.write_string(line[start..i])
		} else {
			// copy word with a random color prefix and reset suffix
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

fn print_mix_stream(colors []string, reset string) {
	if os.args.len > 2 {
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
	return os.input('')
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

// ######### MAIN( ) ##########
fn main() {
	colors_map := color_code_map()

	if os.args.len < 2 || os.args[1] == '--help' {
		print_usage()
		return
	}
	if os.args[1] == '--list' {
		list_colors(colors_map)
		return
	}

	mode := os.args[1]
	// If args supply text for non-mix modes, join them. For streaming mix, we will read stdin.
	mut text := ''
	if os.args.len > 2 {
		text = os.args[2..].join(' ')
	}

	reset := colors_map['reset'] or { '\x1b[0m' }

	// prepare usable codes for mix (exclude reset and background names)
	mut usable_codes := []string{}
	for k, v in colors_map {
		if k == 'reset' { continue }
		if k.starts_with('bg_') { continue }
		usable_codes << v
	}

	// seed RNG: deterministic for the run but different each execution
	now := time.now().unix()
	seed1 := u32(now & 0xffffffff)
	seed2 := u32(((now >> 32) & 0xffffffff) ^ 0x9e3779b9)
	rand.seed([seed1, seed2])

	// handle mix mode: stream-aware
	if mode.to_lower() == 'mix' {
		print_mix_stream(usable_codes, reset)
		return
	}

	// read text from args or stdin (non-mix)
	if text == '' {
		// if piped input or interactive: read all (safe for typical use)
		// Note: For very large non-mix input, user should use mix mode for streaming.
		text = read_stdin_all()
	}

	// try named/hex/combined parsing
	color_prefix := parse_color_spec(mode.to_lower(), colors_map)
	if color_prefix != '' {
		print_colored(color_prefix, text, reset)
		return
	}

	// fallback: unknown spec -> print plain
	print(text)
}
