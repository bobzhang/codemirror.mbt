///|
let number : @string.Regex = re"^(?:[+\-]?(?:nan(?::0x[0-9a-fA-F]+)?|infinity|inf|0x[0-9a-fA-F]+\.?[0-9a-fA-F]*p[+/\-]?[0-9]+|[0-9]+(?:\.[0-9]*)?[eE][+\-]?[0-9]*|[0-9]+\.[0-9]*|0x[0-9a-fA-F]+|[0-9]+))"

///|
/// Keep the reference's ordered opcode alternatives. Its unescaped dots
/// between ASCII parts consume exactly one non-line-terminator UTF-16 unit.
let opcode : @string.Regex = re"^(?:align|block|br(?:_if|_table|_on_(?:cast|data|func|i31|null))?|call(?:_indirect|_ref)?|current_memory|\bdata\b|catch(?:_all)?|delegate|drop|elem|else|end|export|\bextern\b|\bfunc\b)" |
  re"^(?:global(?:\.(?:get|set))?|if|import|local(?:\.(?:get|set|tee))?|loop|module|mut|nop|offset|param|result|rethrow|return(?:_call(?:_indirect|_ref)?)?|select|start)" |
  re"^(?:table(?:\.(?:size|get|set|size|grow|fill|init|copy))?|then|throw|try|type|unreachable|unwind|i(?:32|64)\.(?:store(?:8|16)|(?:load(?:8|16)_[su]))|i64\.(?:load32_[su]|store32))" |
  re"^(?:[fi](?:32|64)\.(?:const|load|store)|f(?:32|64)\.(?:abs|add|ceil|copysign|div|eq|floor|[gl][et]|max|min|mul|nearest|neg?|sqrt|sub|trunc))" |
  re"^(?:i(?:32|64)\.(?:a[dn]d|c[lt]z|(?:div|rem)_[su]|eqz?|[gl][te]_[su]|mul|ne|popcnt|rot[lr]|sh(?:l|r_[su])|sub|x?or)|i64\.extend_[su]_i32|i32\.wrap_i64|i(?:32|64)\.trunc_f(?:32|64)_[su])" |
  re"^(?:f(?:32|64)\.convert_i(?:32|64)_[su]|f64\.promote_f32|f32\.demote_f64|f32\.reinterpret_i32|i32\.reinterpret_f32|f64\.reinterpret_i64|i64\.reinterpret_f64)" |
  re"^(?:memory(?:\.(?:(?:atomic\.(?:notify|wait(?:32|64)))|grow|size))?|i64[^\r\n\u{2028}\u{2029}\u{10000}-\u{10FFFF}]atomic\.(?:load32_u|store32|rmw32\.(?:a[dn]d|sub|x?or|(?:cmp)?xchg)_u))" |
  re"^(?:i(?:32|64)\.atomic\.(?:load(?:(?:8|16)_u)?|store(?:8|16)?|rmw(?:\.(?:a[dn]d|sub|x?or|(?:cmp)?xchg)|(?:8|16)\.(?:a[dn]d|sub|x?or|(?:cmp)?xchg)_u))|v128\.load(?:8x8|16x4|32x2)_[su])" |
  re"^(?:v128\.load(?:8|16|32|64)_splat|v128\.(?:load|store)(?:8|16|32|64)_lane|v128\.load(?:32|64)_zero)" |
  re"^(?:v128[^\r\n\u{2028}\u{2029}\u{10000}-\u{10FFFF}](?:load|store|const|not|andnot|and|or|xor|bitselect|any_true)|i(?:8x16|16x8)\.(?:extract_lane_[su]|(?:add|sub)_sat_[su]|avgr_u))" |
  re"^(?:i(?:8x16|16x8|32x4|64x2)\.(?:neg|add|sub|abs|shl|shr_[su]|all_true|bitmask|eq|ne|[lg][te]_s))" |
  re"^(?:(?:i(?:8x16|16x8|32x4|64x2)|f(?:32x4|64x2))[^\r\n\u{2028}\u{2029}\u{10000}-\u{10FFFF}](?:splat|replace_lane)|i(?:8x16|16x8|32x4)\.(?:(?:[lg][te]_u)|(?:(?:min|max)_[su])))" |
  re"^(?:f(?:32x4|64x2)\.(?:neg|add|sub|abs|nearest|eq|ne|[lg][te]|sqrt|mul|div|min|max|ceil|floor|trunc)|[fi](?:32x4|64x2)\.extract_lane)" |
  re"^(?:i8x16\.(?:shuffle|swizzle|popcnt|narrow_i16x8_[su])|i16x8\.(?:narrow_i32x4_[su]|mul|extadd_pairwise_i8x16_[su]|q15mulr_sat_s)|i16x8\.(?:extend|extmul)_(?:low|high)_i8x16_[su])" |
  re"^(?:i32x4\.(?:mul|dot_i16x8_s|trunc_sat_f64x2_[su]_zero)|i32x4\.(?:(?:extend|extmul)_(?:low|high)_i16x8_|trunc_sat_f32x4_|extadd_pairwise_i16x8_)[su])" |
  re"^(?:i64x2\.(?:mul|(?:extend|extmul)_(?:low|high)_i32x4_[su])|f32x4\.(?:convert_i32x4_[su]|demote_f64x2_zero)|f64x2\.(?:promote_low_f32x4|convert_low_i32x4_[su])|\bany\b|array\.len)" |
  re"^(?:(?:array|struct)(?:\.(?:new_(?:default_)?with_rtt|get(?:_[su])?|set))?|\beq\b|field|i31\.(?:new|get_[su])|\bnull\b)" |
  re"^(?:ref(?:\.(?:(?:[ai]s_(?:data|func|i31))|cast|eq|func|(?:is_|as_non_)?null|test))?|rtt(?:\.(?:canon|sub))?)"

///|
let value_type : @string.Regex = re"^(?:(?:any|data|eq|extern|i31|func)ref|[fi](?:32|64)|i(?:8|16))\b"
