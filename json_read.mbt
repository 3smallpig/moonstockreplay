///|
/// Maximum JSON input size in UTF-16 code units, before parsing.
pub const MAX_JSON_UNITS : Int32 = 2000000

///|
const MAX_JSON_DEPTH : Int32 = 16

///|
fn parse_input(text : String) -> Json raise ReplayError {
  guard text.length() <= MAX_JSON_UNITS else {
    raise Limit("$", "JSON document is too large")
  }
  check_json_depth(text)
  @json.parse(text[:], reject_duplicate_keys=true, preserve_number_repr=true) catch {
    error => raise Invalid("$", error.to_string())
  }
}

///|
fn object_fields(
  value : Json,
  path : String,
  allowed : ArrayView[String],
) -> Map[String, Json] raise ReplayError {
  match value {
    Object(fields) => {
      for key, _ in fields {
        guard allowed.iter().any(field => field == key) else {
          raise Invalid(key_path(path, key), "unknown field")
        }
      }
      fields
    }
    _ => raise Invalid(path, "expected object")
  }
}

///|
fn key_path(parent : String, key : String) -> String {
  let mut simple = !key.is_empty()
  for ch in key {
    if !((ch >= 'a' && ch <= 'z') ||
      (ch >= 'A' && ch <= 'Z') ||
      (ch >= '0' && ch <= '9') ||
      ch == '_') {
      simple = false
      break
    }
  }
  if simple {
    parent + "." + key
  } else {
    parent + "[" + Json::string(key).stringify() + "]"
  }
}

///|
fn field(
  fields : Map[String, Json],
  key : String,
  parent : String,
) -> Json raise ReplayError {
  match fields.get(key) {
    Some(value) => value
    None => raise Invalid(key_path(parent, key), "required field is missing")
  }
}

///|
fn array_at(
  value : Json,
  path : String,
  limit : Int32,
) -> Array[Json] raise ReplayError {
  match value {
    Array(items) => {
      guard items.length() <= limit else {
        raise Limit(path, "too many entries")
      }
      items
    }
    _ => raise Invalid(path, "expected array")
  }
}

///|
fn text_at(value : Json, path : String) -> String raise ReplayError {
  match value {
    String(text) => text
    _ => raise Invalid(path, "expected string")
  }
}

///|
fn quantity_at(value : Json, path : String) -> Int64 raise ReplayError {
  let digits = match value {
    Number(_, repr=Some(spelling)) | String(spelling) => spelling
    _ =>
      raise Invalid(path, "expected unsigned decimal integer or decimal string")
  }
  guard !digits.is_empty() && !(digits.length() > 1 && digits.has_prefix("0")) else {
    raise Invalid(path, "expected canonical unsigned decimal digits")
  }
  let mut quantity = 0L
  let mut overflowed = false
  for digit in digits {
    guard digit >= '0' && digit <= '9' else {
      raise Invalid(path, "expected canonical unsigned decimal digits")
    }
    // Keep checking the spelling even when the magnitude is already too large.
    if !overflowed {
      let unit = (digit.to_int() - '0'.to_int()).to_int64()
      if quantity > (MAX_I64 - unit) / 10L {
        overflowed = true
      } else {
        quantity = quantity * 10L + unit
      }
    }
  }
  guard !overflowed else { raise Overflow(path) }
  quantity
}

///|
fn int32_at(value : Json, path : String) -> Int32 raise ReplayError {
  let n = quantity_at(value, path)
  guard n <= 2147483647L else { raise Overflow(path) }
  n.to_int()
}

///|
fn quantity_field(
  fields : Map[String, Json],
  key : String,
  path : String,
) -> Int64 raise ReplayError {
  quantity_at(field(fields, key, path), key_path(path, key))
}

///|
fn int32_field(
  fields : Map[String, Json],
  key : String,
  path : String,
) -> Int32 raise ReplayError {
  int32_at(field(fields, key, path), key_path(path, key))
}

///|
fn text_field(
  fields : Map[String, Json],
  key : String,
  path : String,
) -> String raise ReplayError {
  text_at(field(fields, key, path), key_path(path, key))
}

///|
// Bound container nesting before the parser; structural errors are left to
// the parser. Backslash escaping is significant only inside JSON strings.
fn check_json_depth(text : String) -> Unit raise ReplayError {
  let mut depth = 0
  let mut in_string = false
  let mut escaped = false
  for ch in text {
    if in_string {
      if escaped {
        escaped = false
      } else if ch == '\\' {
        escaped = true
      } else if ch == '"' {
        in_string = false
      }
    } else {
      match ch {
        '"' => in_string = true
        '[' | '{' => {
          depth += 1
          guard depth <= MAX_JSON_DEPTH else {
            raise Limit("$", "JSON nesting limit exceeded")
          }
        }
        ']' | '}' => if depth > 0 { depth -= 1 }
        _ => ()
      }
    }
  }
}
