module python

import os
import strings

// ######### PYTHON LEXER ##########
pub struct PyLexer {
mut:
    in_triple   bool
    triple_delim u8
}

pub fn new_pylexer() PyLexer {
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
        'with', 'async', 'elif', 'if', 'or', 'yield', 'print'
    ]
}

// lex_line_python tokenizes a line of Python code.
pub fn lex_line_python(mut lx PyLexer, line string) []map[string]string {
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
        out << {'text': ch.ascii_str(), 'type': 'punct'}
        i++
    }

    return out
}

// process_stream_python processes a stream of Python code.
pub fn process_stream_python(theme map[string]string, reset string, debug_mode bool) {
    mut lx := new_pylexer()
    mut reader := os.stdin()
    buf_size := 4096
    mut buf := []u8{len: buf_size}
    mut partial := []u8{}
    for {
        n := reader.read(mut buf) or { 0 }
        if n == 0 {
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

// detect_python returns a score for how likely the sample is Python code.
pub fn detect_python(sample string) int {
    mut score := 0

    // High confidence patterns
    if sample.contains('def ') {
        score += 3
    }
    if sample.contains('class ') {
        score += 3
    }
    if sample.contains('import ') || sample.contains('from ') {
        score += 2
    }
    
    // Medium confidence patterns
    if sample.contains('__init__') {
        score += 2
    }
    if sample.contains('self.') {
        score += 2
    }
    if sample.contains('lambda ') {
        score += 1
    }

    // Shebang detection
    if sample.starts_with('#!') && sample.contains('python') {
        score += 10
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