module vlang

import os
import strings

// ######### V LEXER ##########
pub struct VLexer {
mut:
    in_comment bool
}

pub fn new_vlexer() VLexer {
    return VLexer{}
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

// lex_line_v tokenizes a line of V code.
pub fn lex_line_v(mut lx VLexer, line string) []map[string]string {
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

// process_stream_v processes a stream of V code.
pub fn process_stream_v(theme map[string]string, reset string, debug_mode bool) {
    mut lx := new_vlexer()
    mut reader := os.stdin()
    buf_size := 4096
    mut buf := []u8{len: buf_size}
    mut partial := []u8{}
    for {
        n := reader.read(mut buf) or { 0 }
        if n == 0 {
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

// detect_v returns a score for how likely the sample is V code.
pub fn detect_v(sample string) int {
    mut score := 0

    // High confidence patterns
    if sample.contains('fn ') {
        score += 3
    }
    if sample.contains('module ') {
        score += 3
    }
    if sample.contains('import ') {
        score += 2
    }
    
    // Medium confidence patterns
    if sample.contains(':= ') {
        score += 2
    }
    if sample.contains('pub ') {
        score += 2
    }
    if sample.contains('mut ') {
        score += 2
    }
    if sample.contains('struct ') {
        score += 2
    }

    // V-specific syntax
    if sample.contains('or {') {
        score += 3
    }
    if sample.contains('}!') {
        score += 3
    }
    if sample.contains('?.') {
        score += 2
    }

    return score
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