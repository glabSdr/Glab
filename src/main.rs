// main.rs
use std::collections::HashMap;
use std::fs;
use std::process::{Command, exit};

#[derive(Debug, Clone)]
enum DataType {
    Integer,
    String,
}

#[derive(Debug, Clone, Copy)]
enum Slot {
    Local(u64),
    Ref(u64),
}

type Vars = HashMap<String, (Slot, DataType)>;

fn emit_load(vars: &Vars, name: &str, reg: &str, out: &mut String) {
    match vars.get(name) {
        Some((Slot::Local(o), _)) => out.push_str(&format!("    mov {reg}, [rbp - {o}]\n")),
        Some((Slot::Ref(o), _)) => {
            out.push_str(&format!("    mov {reg}, [rbp + {o}]\n"));
            out.push_str(&format!("    mov {reg}, [{reg}]\n"));
        }
        None => out.push_str(&format!("    mov {reg}, {name}\n")),
    }
}

fn emit_store(vars: &Vars, name: &str, reg: &str, out: &mut String) {
    let var = vars.get(name);
    match var {
        Some((Slot::Local(o), _)) => out.push_str(&format!("    mov [rbp - {o}], {reg}\n")),
        Some((Slot::Ref(o), _)) => {
            out.push_str(&format!("    mov r11, [rbp + {o}]\n"));
            out.push_str(&format!("    mov [r11], {reg}\n"));
        }
        None => panic!("unknown variable: {}", name),
    }
}

fn emit_addr(vars: &Vars, name: &str, reg: &str, out: &mut String) {
    match vars.get(name) {
        Some((Slot::Local(o), _)) => out.push_str(&format!("    lea {reg}, [rbp - {o}]\n")),
        Some((Slot::Ref(o), _)) => out.push_str(&format!("    mov {reg}, [rbp + {o}]\n")),
        None => panic!("can't pass literal by reference: {}", name),
    }
}

fn main() {
    let mut global_counter: u64 = 0;
    let mut section_bss = fs::read_to_string("./core_lib/bss.asm").unwrap();
    section_bss.push_str("\n\n");
    let mut section_data = "section .data\n".to_string();
    let mut tables: Vec<(usize, usize)> = Vec::new();
    let mut table_name_to_index: HashMap<String, usize> = HashMap::new();
    let mut functions: HashMap<String, String> = HashMap::new();

    let raws = fs::read_to_string("./tests/main.gl").unwrap();

    let mut s = String::new();
    for row in raws.lines() {
        if row.trim_start().starts_with("//") {
            continue;
        }
        s.push_str(row);
        s.push('\n');
    }

    for row in s.split(';') {
        let row = row.trim();
        if row.is_empty() {
            continue;
        }

        let (cmd, etc) = row.split_once(' ').unwrap();

        match cmd {
            "f" => {
                let (head, body) = etc.split_once("::").unwrap();
                let head = head.trim();
                let (name, args) = match head.split_once(' ') {
                    Some(pair) => pair,
                    None => (head, ""),
                };

                if functions.contains_key(name) {
                    panic!("function duplication: {}", name);
                }

                let mut vars: Vars = HashMap::new();
                let mut arg_off = 16;
                for arg in args.split(',') {
                    let arg = arg.trim();
                    if arg.is_empty() {
                        continue;
                    }
                    let (arg_name, arg_type) = arg.split_once(':').unwrap();
                    let data_type = match arg_type.trim() {
                        "i64" => DataType::Integer,
                        _ => panic!("Invalid type!"),
                    };
                    vars.insert(arg_name.trim().to_string(), (Slot::Ref(arg_off), data_type));
                    arg_off += 8;
                }

                let mut local_off = 0;
                let mut body_asm = String::new();

                for body_row in body.lines() {
                    let body_row = body_row.trim();
                    if body_row.is_empty() {
                        continue;
                    }

                    let (cmd, etc) = body_row.split_once(' ').unwrap();
                    match cmd {
                        "+" | "-" | "*" => {
                            let op = match cmd {
                                "+" => "add",
                                "-" => "sub",
                                "*" => "imul",
                                _ => panic!("Unknown operator: {}", cmd),
                            };
                            let (inlet, outlet) = etc.split_once("->").unwrap();
                            let mut operands = inlet.split_whitespace();

                            emit_load(&vars, operands.next().unwrap(), "rax", &mut body_asm);
                            for x in operands {
                                emit_load(&vars, x, "rcx", &mut body_asm);
                                body_asm.push_str(&format!("    {op} rax, rcx\n"));
                            }
                            emit_store(&vars, outlet.trim(), "rax", &mut body_asm);
                        },
                        "/" => {
                            let (inlet, outlet) = etc.split_once("->").unwrap();
                            let mut operands = inlet.split_whitespace();
                            emit_load(&vars, operands.next().unwrap(), "rax", &mut body_asm);
                            for x in operands {
                                emit_load(&vars, x, "rcx", &mut body_asm);
                                body_asm.push_str(&format!("    cqo\n"));
                                body_asm.push_str(&format!("    idiv rcx\n"));
                            }
                            emit_store(&vars, outlet.trim(), "rax", &mut body_asm);
                        },
                        "++" | "--" => {
                            let op = if cmd == "++" { "inc" } else { "dec" };
                            let operand = etc.trim();
                            emit_load(&vars, operand, "rax", &mut body_asm);
                            body_asm.push_str(&format!("    {op} rax\n"));
                            emit_store(&vars, operand, "rax", &mut body_asm);
                        },
                        "==" | "!=" | ">" | ">=" | ">" | "<=" => {
                            let (inlet, outlet) = etc.split_once("->").unwrap();
                            let (r1, r2) = inlet.split_once(' ').unwrap();
                            emit_load(&vars, r1, "rax", &mut body_asm);
                            emit_load(&vars, r2, "rbx", &mut body_asm);
                            body_asm.push_str(&format!("    cmp rax, rbx\n"));
                            body_asm.push_str(match cmd {
                                "==" => "    sete al\n",
                                "!=" => "    setne al\n",
                                ">" => "    setg al\n",
                                ">=" => "    setge al\n",
                                "<" => "    setl al\n",
                                "<=" => "    setle al\n",
                                _ => panic!()
                            });
                            body_asm.push_str("    movzx rax, al\n");
                            emit_store(&vars, outlet.trim(), "rax", &mut body_asm);
                        }
                        "if" => {
                            let (inlet, outlet) = etc.split_once("->").unwrap();
                            let inlet = inlet.trim();
                            let (if_yes_part, if_no_part) = outlet.split_once("else").unwrap();
                            let if_yes_tokens: Vec<&str> = if_yes_part.split_whitespace().collect();
                            let if_no_tokens: Vec<&str> = if_no_part.split_whitespace().collect();
                            let (&if_yes_fname, if_yes_args) = if_yes_tokens.split_first().unwrap();
                            let (&if_no_fname, if_no_args) = if_no_tokens.split_first().unwrap();

                            let if_no_label = global_counter;
                            global_counter += 1;
                            let if_end_label = global_counter;
                            global_counter += 1;
                            emit_load(&vars, inlet, "rax", &mut body_asm);
                            body_asm.push_str(&format!("    jne {name}_if_{if_no_label}\n"));

                            let mut emit_branch = |fname: &str, args: &[&str], asm: &mut String| {
                                for a in args.iter().rev() {
                                    emit_addr(&vars, a, "rax", asm);
                                    asm.push_str("    push rax\n");
                                }
                                asm.push_str(&format!("    call {fname}\n"));
                                if !args.is_empty() {
                                    asm.push_str(&format!("    add rsp, {}\n", 8 * args.len()));
                                }
                            };

                            emit_branch(if_yes_fname, if_yes_args, &mut body_asm);
                            body_asm.push_str(&format!("    jmp {name}_if_{if_end_label}\n"));
                            body_asm.push_str(&format!("{name}_if_{if_no_label}:\n"));
                            emit_branch(if_no_fname, if_no_args, &mut body_asm);
                            body_asm.push_str(&format!("{name}_if_{if_end_label}:\n"));
                        }
                        "call" => {
                            let mut parts = etc.split_whitespace();
                            let fname = parts.next().unwrap();
                            let call_args: Vec<&str> = parts.collect();
                            for a in call_args.iter().rev() {
                                emit_addr(&vars, a, "rax", &mut body_asm);
                                body_asm.push_str("    push rax\n");
                            }
                            body_asm.push_str(&format!("    call {fname}\n"));
                            if !call_args.is_empty() {
                                body_asm
                                    .push_str(&format!("    add rsp, {}\n", 8 * call_args.len()));
                            }
                        }
                        "println" => {
                            let (_, data_type) = vars.get(etc.trim()).unwrap();
                            match data_type {
                                DataType::Integer => {
                                    emit_load(&vars, etc.trim(), "rdi", &mut body_asm);
                                    body_asm.push_str("    call println_int\n");
                                }
                                DataType::String => panic!(),
                            }
                        }
                        "tget"| "t++" |  "t--" | "tset" | "t+" | "t-" | "ttransfer" => {
                            let mut parts = etc.split_whitespace();
                            let table = parts.next().unwrap().clone();
                            let table: usize = *table_name_to_index.get(table).unwrap();
                            let table = table.to_string();
                            let row = parts.next().unwrap();

                            emit_load(&vars, &table, "rdi", &mut body_asm);
                            emit_load(&vars, row.trim(), "rsi", &mut body_asm);

                            match cmd {
                                "tget" | "t++" |  "t--" => {
                                    let op = match cmd {
                                        "tget" => "get",
                                        "t++" => "inc",
                                        "t--" => "dec",
                                        _ => panic!()
                                    };

                                    if op == "get" {
                                        let col = parts.next().unwrap();
                                        emit_load(&vars, col.trim(), "rdx", &mut body_asm);
                                        body_asm.push_str(&format!("    call table.{}\n", op));
                                        let output = parts.last().unwrap();
                                        println!("tget var: {}", output);
                                        emit_store(&vars, output, "rax", &mut body_asm);
                                    } else {
                                        body_asm.push_str(&format!("    call table.{}\n", op));
                                    }
                                },

                                "tset" | "t+" | "t-" => {
                                    let op = match cmd {
                                        "tset" => "set",
                                        "t+" => "add",
                                        "t-" => "sub",
                                        _ => panic!()
                                    };

                                    if op == "set" {
                                        let col = parts.next().unwrap();
                                        let value = parts.next().unwrap();
                                        emit_load(&vars, col.trim(), "rdx", &mut body_asm);
                                        emit_load(&vars, value.trim(), "rcx", &mut body_asm);
                                        body_asm.push_str(&format!("    call table.{}\n", op));
                                    } else {
                                        body_asm.push_str(&format!("    call table.{}\n", op));
                                    }
                                },

                                "ttransfer" => {
                                    let (col, etc) = etc.split_once(' ').unwrap();
                                    let (value, destination_col) = etc.split_once(' ').unwrap();
                                    emit_load(&vars, col.trim(), "rdx", &mut body_asm);
                                    emit_load(&vars, value.trim(), "rcx", &mut body_asm);
                                    body_asm.push_str("    call table.sub\n");
                                    emit_load(&vars, destination_col.trim(), "rdx", &mut body_asm);
                                    body_asm.push_str("    call table.add\n");
                                }

                                "->" => {
                                    let (r1, r2) = etc.split_once(' ').unwrap();
                                    let r1 = r1.trim();
                                    let r2 = r2.trim();
                                    let is_r1_reg = matches!(r1, "rax" | "rbx" | "rcx" | "rdx" | "rsi" | "rdi" | "rbp" | "rsp" | "r8" | "r9" | "r10" | "r11" | "r12" | "r13" | "r14" | "r15");
                                    let is_r2_reg = matches!(r2, "rax" | "rbx" | "rcx" | "rdx" | "rsi" | "rdi" | "rbp" | "rsp" | "r8" | "r9" | "r10" | "r11" | "r12" | "r13" | "r14" | "r15");

                                    if is_r1_reg && is_r2_reg {
                                        body_asm.push_str(&format!("    mov {}, {}\n", r2, r1));
                                    } else if is_r1_reg && !is_r2_reg {
                                        emit_store(&vars, r2, r1, &mut body_asm);
                                    } else if !is_r1_reg && is_r2_reg {
                                        emit_load(&vars, r1, r2, &mut body_asm);
                                    } else {
                                        panic!();
                                    }
                                }

                                _ => panic!(),
                            }
                        }
                        _ => {
                            let name = cmd.trim_end_matches(':');
                            let (data_type, v) = etc.split_once(' ').unwrap();
                            match data_type {
                                "i64" => {
                                    local_off += 8;
                                    vars.insert(
                                        name.to_string(),
                                        (Slot::Local(local_off), DataType::Integer),
                                    );
                                    body_asm.push_str(&format!(
                                        "    mov qword [rbp - {}], {}\n",
                                        local_off,
                                        v.trim()
                                    ));
                                }
                                _ => panic!("Invalid type!"),
                            }
                        }
                    }
                }
                if name == "_start" {
                    body_asm.push_str("    jmp _finish\n");
                }

                let frame = (local_off + 15) / 16 * 16;
                let function_section = format!(
                    "{name}:\n    push rbp\n    mov rbp, rsp\n    sub rsp, {frame}\n{body_asm}    leave\n    ret\n\n"
                );

                functions.insert(name.to_string(), function_section);
            }

            "t" => {
                let (table_name, etc) = etc.split_once(' ').unwrap();
                let (table_type, etc) = etc.split_once(' ').unwrap();
                let (height, width) = etc.split_once(' ').unwrap();
                let table_name = table_name.trim();
                let table_type = table_type.trim();
                let height: usize = height.trim().parse().unwrap();
                let width: usize = width.trim().parse().unwrap();

                if table_type != "i64" {
                    panic!("Only int type of tables are supported");
                }

                tables.push((width, height));
                table_name_to_index.insert(table_name.to_string(), tables.len() - 1);
            }

            "asm" => {
                let (name, body) = etc.split_once("::").unwrap();
                functions.insert(name.to_string(), format!("{}:\n{}\n\n", name, body.trim()));
            }
            _ => {
                let name = cmd.trim().trim_end_matches(':');
                let (data_type, v) = etc.split_once(' ').unwrap();
                match data_type {
                    "i64" => {
                        section_data.push_str(&format!("{}: dq {}\n\n", name, v));
                    }
                    "str" => {
                        let s = v.trim();
                        let len = s.len() + 1;
                        section_data.push_str(&format!(
                            "{}: db \"{}\", 10\n{}.len: dq {}\n\n",
                            name, s, name, len
                        ));
                    }

                    _ => panic!("Invalid datatype!"),
                }
            }
        }
    }

    if ! tables.is_empty() {
        let mut total_length = 0;
        let mut table_start = "_ts dq".to_string();
        let mut starts = "_tr_s dq".to_string();
        let mut start_len = 0;
        let mut ends = "_tr_e dq".to_string();

        for (w, h) in tables.iter() {
            table_start.push_str(&format!(" {},", start_len));
            for _ in 0..*h {
                let start = total_length;
                starts.push_str(&format!(" {},", start));

                total_length += w;
                let end = total_length - 1;
                ends.push_str(&format!(" {},", end));

                start_len += 1;
            }
        }

        table_start.pop();
        table_start.push('\n');
        starts.pop();
        starts.push('\n');
        ends.pop();
        ends.push('\n');

        section_data.push_str(&table_start);
        section_data.push_str(&starts);
        section_data.push_str(&ends);
        section_bss.push_str(&format!("    _t resq {}\n", total_length));
    }

    if !functions.contains_key("_start") {
        panic!("Can not find required function _start");
    }

    let mut prog = fs::read_to_string("./core_lib/def.asm").unwrap();
    prog.push_str("global _start\n\n");

    prog.push_str(&section_bss);
    prog.push_str("\n\n");

    prog.push_str(&section_data);
    prog.push('\n');

    prog.push_str("section .text\n");
    for func in functions.values() {
        prog.push_str(func)
    }

    prog.push_str(&fs::read_to_string("./core_lib/alloc/helpers.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/alloc/alloc.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/alloc/free.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/collections/vector.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/collections/string.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/finish.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/println_int.asm").unwrap());
    prog.push('\n');
    prog.push_str(&fs::read_to_string("./core_lib/println_str.asm").unwrap());
    prog.push('\n');
    if !tables.is_empty() {
        prog.push_str(&fs::read_to_string("./core_lib/table.asm").unwrap());
        prog.push('\n');
    }
    fs::write("./output/dist.asm", prog).unwrap();

    let nasm_status = Command::new("nasm")
        .args(["-f", "elf64", "./output/dist.asm", "-o", "./output/output.o"])
        .status()
        .expect("Failed to start nasm. Is it installed and in your PATH?");

    if !nasm_status.success() {
        eprintln!("NASM failed with exit code: {:?}", nasm_status.code());
        exit(1);
    }

    let ld_status = Command::new("ld")
        .args(["./output/output.o", "-o", "./output/main"])
        .status()
        .expect("Failed to start ld");

    if !ld_status.success() {
        eprintln!("Linker failed with exit code: {:?}", ld_status.code());
        exit(1);
    }
}