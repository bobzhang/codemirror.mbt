///|
let type_words : Array[String] = ["-type", "-spec", "-export_type", "-opaque"]

///|
let keyword_words : Array[String] = [
  "after", "begin", "catch", "case", "cond", "end", "fun", "if", "let", "of", "query",
  "receive", "try", "when",
]

///|
let separator_words : Array[String] = ["->", ";", ","]

///|
let operator_atom_words : Array[String] = [
  "and", "andalso", "band", "bnot", "bor", "bsl", "bsr", "bxor", "div", "not", "or",
  "orelse", "rem", "xor",
]

///|
let operator_symbol_words : Array[String] = [
  "=", "+", "-", "*", "/", ">", ">=", "<", "=<", "=:=", "==", "=/=", "/=", "||",
  "<-", "!",
]

///|
let open_paren_words : Array[String] = ["<<", "(", "[", "{"]

///|
let close_paren_words : Array[String] = ["}", "]", ")", ">>"]

///|
let guard_words : Array[String] = [
  "is_atom", "is_binary", "is_bitstring", "is_boolean", "is_float", "is_function",
  "is_integer", "is_list", "is_number", "is_pid", "is_port", "is_record", "is_reference",
  "is_tuple", "atom", "binary", "bitstring", "boolean", "function", "integer", "list",
  "number", "pid", "port", "record", "reference", "tuple",
]

///|
let bif_words : Array[String] = [
  "abs", "adler32", "adler32_combine", "alive", "apply", "atom_to_binary", "atom_to_list",
  "binary_to_atom", "binary_to_existing_atom", "binary_to_list", "binary_to_term",
  "bit_size", "bitstring_to_list", "byte_size", "check_process_code", "contact_binary",
  "crc32", "crc32_combine", "date", "decode_packet", "delete_module", "disconnect_node",
  "element", "erase", "exit", "float", "float_to_list", "garbage_collect", "get",
  "get_keys", "group_leader", "halt", "hd", "integer_to_list", "internal_bif", "iolist_size",
  "iolist_to_binary", "is_alive", "is_atom", "is_binary", "is_bitstring", "is_boolean",
  "is_float", "is_function", "is_integer", "is_list", "is_number", "is_pid", "is_port",
  "is_process_alive", "is_record", "is_reference", "is_tuple", "length", "link",
  "list_to_atom", "list_to_binary", "list_to_bitstring", "list_to_existing_atom",
  "list_to_float", "list_to_integer", "list_to_pid", "list_to_tuple", "load_module",
  "make_ref", "module_loaded", "monitor_node", "node", "node_link", "node_unlink",
  "nodes", "notalive", "now", "open_port", "pid_to_list", "port_close", "port_command",
  "port_connect", "port_control", "pre_loaded", "process_flag", "process_info", "processes",
  "purge_module", "put", "register", "registered", "round", "self", "setelement",
  "size", "spawn", "spawn_link", "spawn_monitor", "spawn_opt", "split_binary", "statistics",
  "term_to_binary", "time", "throw", "tl", "trunc", "tuple_size", "tuple_to_list",
  "unlink", "unregister", "whereis",
]
