///|
const USAGE : String = "Usage: moonstockreplay compare <file.json|->\nUse '-' for UTF-8 JSON on standard input.\n"

///|
fn main {
  let args = arguments()
  match args {
    ["--help"] | ["-h"] => emit(false, USAGE)
    ["compare", source] => compare_source(source)
    _ => fail(2, "usage", "$", USAGE.trim().to_owned())
  }
}

///|
fn compare_source(source : String) -> Unit {
  read_utf8(source, @stock.MAX_JSON_UNITS * 3 + 3, (status, text) => {
    match status {
      0 =>
        try @stock.compare_json(text) catch {
          error => {
            set_exit(1)
            emit(true, @stock.error_json(error).stringify() + "\n")
          }
        } noraise {
          result => emit(false, result.stringify() + "\n")
        }
      1 => fail(1, "limit", "$", "JSON document is too large")
      2 => fail(1, "invalid", "$", "input is not valid UTF-8")
      _ => fail(1, "io", "$", text)
    }
  })
}

///|
fn fail(exit : Int32, code : String, path : String, message : String) -> Unit {
  let document : Json = {
    "schema_version": 1,
    "error": { "code": code, "path": path, "message": message },
  }
  set_exit(exit)
  emit(true, document.stringify() + "\n")
}
