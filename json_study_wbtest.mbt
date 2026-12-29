///|
test "strict JSON quantities never round through Double" {
  let json = parse_input(
    "[9223372036854775807,\"9007199254740993\",9223372036854775808,1e0,1.0,\"01\",-0]",
  )
  let entries = array_at(json, "$", 7)
  assert_eq(quantity_at(entries[0], "a"), MAX_I64)
  assert_eq(quantity_at(entries[1], "b"), 9007199254740993L)
  assert_true(
    capture(() => quantity_at(entries[2], "c")) is Some(Overflow("c")),
  )
  for i in 3..<7 {
    assert_true(
      capture(() => quantity_at(entries[i], "bad")) is Some(Invalid("bad", _)),
    )
  }
}

///|
test "strict JSON rejects duplicate fields, escaped duplicate keys, and deep documents" {
  assert_true(
    capture(() => parse_input("{\"x\":1,\"x\":2}")) is Some(Invalid("$", _)),
  )
  assert_true(
    capture(() => parse_input("{\"x\":1,\"\\u0078\":2}"))
    is Some(Invalid("$", _)),
  )
  assert_true(
    capture(() => parse_input("[[[[[[[[[[[[[[[[[0]]]]]]]]]]]]]]]]]"))
    is Some(Limit("$", _)),
  )
  assert_eq(
    text_at(parse_input("\"[[[[[[[[[[[[[[[[[\""), "$"),
    "[[[[[[[[[[[[[[[[[",
  )
}

///|
test "strict study schema reports missing, unknown, and version paths" {
  assert_true(
    capture(() => decode_study("{}")) is Some(Invalid("$.schema_version", _)),
  )
  assert_true(
    capture(() => decode_study("{\"extra\":0}")) is Some(Invalid("$.extra", _)),
  )
  assert_true(
    capture(() => decode_study("{\"schema_version\":2}"))
    is Some(Invalid("$.schema_version", _)),
  )
}
