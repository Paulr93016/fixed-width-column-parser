# fixed-width-column-parser

Extract fields from fixed-width column text by byte offset, using only bash builtins.

```bash
. ./fixed_width_column_parser.sh

line="John      Doe       42"

# Parse several fields at once. Spec format is name:start:length.
fwc_parse "$line" 'first:0:10' 'last:10:10' 'age:20:2'
# first=John
# last=Doe
# age=42

# Or pull a single slice with no trailing newline.
age="$(fwc_field "$line" 20 2)"
# age=42
```

## Why this exists

Fixed-width files are still everywhere: mainframe exports, bank statement
files, log formats that predate CSV. The usual shell approach is `cut -c`, but
that counts characters, not bytes, and it re-reads the file once per field. This
library takes a line you already have in a variable and slices it with bash's
substring expansion, so a whole record costs one pass and no subprocesses.

The trade-off is that offsets are **byte** offsets, not character offsets. For
ASCII data the two are identical. For UTF-8 data with multibyte characters, a
field boundary that falls in the middle of a multibyte sequence will split that
sequence. That is the correct behaviour for a fixed-width format defined in
terms of bytes, and it is what the brief asks for, but it is worth knowing.

## API

Both functions are defined when the script is sourced.

### `fwc_parse <line> <spec>...`

Each spec is `name:start:length`, where `start` is a 0-based byte offset into
the line and `length` is a count of bytes. Prints one `name=value` line per
spec, in the order given. Returns 0 on success, 1 on a malformed spec, 2 if
called with fewer than two arguments. On any failure nothing is printed.

### `fwc_field <line> <start> <length>`

Prints the raw slice with no trailing newline, so it is safe to capture with
`$(...)`. Returns 0 on success, 1 if `start` or `length` is not a non-negative
integer.

## Edge cases

- A single trailing `\r` is stripped from the line, so CRLF files parse the same
  as LF files.
- A `length` that runs past the end of the line truncates to what is available.
- A `start` past the end of the line yields an empty value rather than an error;
  short trailing records are common in fixed-width data.
- `length` of `0` is allowed and yields an empty value.
- Field names must be non-empty; `start` and `length` must be non-negative
  decimal integers with no sign or whitespace.
