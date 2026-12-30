///|
/// An error carries a stable category and a location relative to the operation's input.
#derive(Debug, Eq)
pub suberror ReplayError {
  Invalid(String, String)
  Limit(String, String)
  Overflow(String)
}

///|
pub fn ReplayError::code(self : ReplayError) -> String {
  match self {
    Invalid(_, _) => "invalid"
    Limit(_, _) => "limit"
    Overflow(_) => "overflow"
  }
}

///|
pub fn ReplayError::path(self : ReplayError) -> String {
  match self {
    Invalid(path, _) | Limit(path, _) | Overflow(path) => path
  }
}

///|
pub fn ReplayError::message(self : ReplayError) -> String {
  match self {
    Invalid(_, message) | Limit(_, message) => message
    Overflow(_) =>
      "integer exceeds the supported range for this field or calculation"
  }
}

///|
fn ReplayError::within(self : ReplayError, parent : String) -> ReplayError {
  match self {
    Invalid(path, message) => Invalid(parent + "." + path, message)
    Limit(path, message) => Limit(parent + "." + path, message)
    Overflow(path) => Overflow(parent + "." + path)
  }
}

///|
fn ReplayError::at_root(self : ReplayError) -> ReplayError {
  if self.path().has_prefix("$") {
    self
  } else {
    self.within("$")
  }
}
