///|
extern "js" fn arguments() -> FixedArray[String] =
  #| () => process.argv.slice(2)

///|
extern "js" fn set_exit(status : Int32) -> Unit =
  #| (status) => { process.exitCode = status; }

///|
extern "js" fn emit(stderr : Bool, text : String) -> Unit =
  #| (stderr, text) => {
  #|   const stream = stderr ? process.stderr : process.stdout;
  #|   stream.once('error', () => { process.exitCode ||= 1; });
  #|   stream.write(text);
  #| }

///|
/// Collect at most the worst-case UTF-8 size for the MoonBit input limit.
/// A single leading UTF-8 BOM is stripped by TextDecoder.
extern "js" fn read_utf8(
  source : String,
  max_bytes : Int32,
  finish : (Int32, String) -> Unit,
) -> Unit =
  #| (source, maxBytes, finish) => {
  #|   const fs = require('node:fs');
  #|   const stdin = source === '-';
  #|   const read = async () => {
  #|     const stream = stdin ? process.stdin : fs.createReadStream(source);
  #|     const buffers = [];
  #|     let bytes = 0;
  #|     for await (const chunk of stream) {
  #|       bytes += chunk.byteLength;
  #|       if (bytes > maxBytes) return [1, ''];
  #|       buffers.push(chunk);
  #|     }
  #|     try {
  #|       return [0, new TextDecoder('utf-8', { fatal: true }).decode(Buffer.concat(buffers, bytes))];
  #|     } catch (error) {
  #|       if (error.code !== 'ERR_ENCODING_INVALID_ENCODED_DATA') throw error;
  #|       return [2, ''];
  #|     }
  #|   };
  #|   read().then(([code, text]) => finish(code, text), (error) => {
  #|     finish(3, `cannot read input (${error.code ?? 'I/O error'})`);
  #|   });
  #| }
