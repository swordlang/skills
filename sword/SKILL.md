---
name: sword
description: Write programs in Sword, the systems language whose compiler is shield (.sword files). Covers what differs from Go and C, errors and optionals, memory through allocators, tasks and the race checker, channels, the standard library and tests. Use when writing, fixing or reviewing Sword code, or when a .sword file fails to compile.
---

# Writing Sword

Sword reads like Go, but it has no garbage collector, nothing allocates unless
it is handed an allocator, bindings are immutable unless they
say `mut`, and the compiler refuses a program in which two tasks could touch
the same memory at once. This file covers what costs a compile-and-fix cycle
when it is guessed. It is written for Sword 0.4.4; `shield --version`
says which one is installed.

The language itself is documented at https://swordlang.com: the
[tour](https://swordlang.com/tour/) teaches it, the
[reference](https://swordlang.com/reference/) is for spelling something
exactly. Every program in `examples/` here builds and runs on 0.4.4.

## Building and running

```sh
shield hello.sword -o hello     # one file is a program
./hello
shield app/ -o app              # a directory is one package
shield test app/                # runs the Test... functions in app/*_test.sword
```

`shield` prints a diagnostic with the line and usually says what to write
instead. Read it before changing anything else.

## A program

```sword
import "std/io"

func main() !int {
    try io.Println("hello,", 42, 1.5, true)
    try io.Printf("{} items, {.2} each\n", 3, 0.5)
    return 0
}
```

`main` returns `int` (the exit status), `!int` or `!void`; a failing `main`
exits with the error's code. There are no semicolons. `Printf` takes `{}` for
any value, `{x}` for hex, `{.3}` for three decimals; no `%d`.

## Bindings and types

```sword
x := 1                 // immutable; an untyped integer literal is int (i64)
mut y := 2             // mutable
n u64 = 5              // a type: name, type, value. No colon, no `var`
mut acc u64 = 0        // a counter compared with a u64 must be a u64
const Size = 64        // package level only
```

- `0u64` does not exist: write `n u64 = 0` or `u64(0)`.
- A conversion is a call, `f64(x)`, `u8(n)`, `int(code)`. There is no `as`. A
  pointer does not convert to a number.
- There are no character literals: `'a'` does not lex. Write `"a"[0]` or 97.
- `for i in 0..n` gives `i` the type of `n`; `for x in xs` walks a slice.
- `[]T` is a slice, `[N]T` an array (a value, copied), `[N]u8{}` a zeroed
  buffer, `xs[..]` all of it as a slice, `xs[a..b]` part of it.
- `*T` is never null; `?*T` may be. `~x` is the complement, `^` xor.
- A statement on its own must call, send or receive: `x + 1` alone is refused.

## Structs, enums, methods, interfaces

```sword
struct Point {
    x i64              // one field a line, name then type, no commas
    y i64
}

p := Point{x: 1, y: 2}          // a literal names every field
r := Req{path: "/", ...nil}     // optional (?T) fields left out are nil

func (mut s *Stack) Push(v i64) !void { ... }   // writes through s
func (s *Stack) Len() u64 { ... }               // only reads

interface Counter {
    mut Add(n i64)             // a method that writes is `mut` here too
    Total() i64
}
count(&sum)                    // only a pointer satisfies an interface
```

- `Point{}` and `Point{x: 1}` are refused; so are `T{nil}` and `else nil`.
- A method needs a struct receiver. A temporary works as a receiver
  (`time.Since(start).AsMillis()`) unless the method is `mut`.
- An interface method that writes through its receiver is declared
  `mut Name(...)`, and only a `mut` interface value can call it:
  `func f(mut a mem.Allocator)`.
- An enum `switch` without `default` must name every member.
- No closures and no anonymous functions. A function value names one
  top-level function; state that a callback needs goes in a struct behind an
  interface.

## Errors and optionals

```sword
error Empty = "the stack is empty"   // declared before error.Empty is used

func pop(mut s *Stack) !i64 {
    if s.n == 0 {
        return error.Empty
    }
    ...
}

v := try pop(&s)                     // pass the failure up
w := pop(&s) catch 0                 // or use a value instead
pop(&s) catch |e| {                  // or look at it
    try io.Println(nameof(e), e.Message())
}
x := m.Get(k) orelse 0               // ?T: nil or a value
if p := maybe { ... }                // unwrap ?T
(m.Get(k) orelse 0) != 5             // orelse and catch bind below everything
```

- A `!T` cannot be dropped: `try` it, `catch` it, or assign it.
- `try` on something that cannot fail is refused.
- `defer` runs when the block it sits in ends, not the function; `errdefer`
  only when that block is left through an error.

## Memory

Nothing allocates without an `Allocator`, in the standard library too, so a
function that takes none cannot touch the heap. For a program or a test, an
arena over a stack buffer:

```sword
import "std/mem"
import "std/strings"

mut backing := [65536]u8{}
mut arena := mem.NewArena(backing[..])
xs := mem.Alloc[i64](&arena, 16) orelse return error.OutOfMemory
s := try strings.Concat(&arena, a, b)
```

`mem.NewSystem()` is the C heap, with `mem.Free`. A slice of a local array or
a pointer to a local stays in its function: it cannot be returned, stored
where a parameter points, put in a `shared` value or sent on a channel. What
leaves a function comes from an allocator it was handed.

## Tasks

```sword
scope {                                // the closing brace waits for every task
    for part in data.chunks(16) {
        spawn fill(part, 2)            // spawn takes one call and nothing else
    }
}
parallel for i in 0..n reduce(+: sum) { sum += f(i) }
mut hits := atomic[u64](0)             // hits.Add(1), hits.Load()
mut table := shared[Table](t)          // lock m := &table { ... }
```

`spawn` exists only inside `scope`. Two tasks touching the same memory, under
any name, is a compile error unless both only read, or each has its own piece
of a `chunks` partition. `atomic[T]` and `shared[T]` are how several tasks
change one thing. The full set of rules, and what each refusal means, is in
[reference/concurrency.md](reference/concurrency.md).

## Channels

```sword
mut jobs := try chan[u64](&arena, 4)   // no import; memory from an allocator
try jobs <- v                          // send; fails if closed
for job := <-jobs { ... }              // receive gives ?T, nil once closed and empty
close(jobs)
select {
case j := <-jobs: ...
case <-quit: return
default: ...
}
```

## The standard library

`std/io`, `std/os`, `std/fs`, `std/strings`, `std/mem`, `std/time`,
`std/http`, `std/json`, `std/testing` and more; what is in the common ones and
how they are called is in [reference/std.md](reference/std.md). A function
that needs memory says so in its signature with a `mem.Allocator` parameter.

## Tests

A file ending `_test.sword` beside the code, in the same package:

```sword
package stack

import "std/testing"

func TestPushPop(mut t *testing.T) !void {
    mut s := New()
    try s.Push(2)
    t.Equal(try s.Pop(), 2)       // records a failure and carries on
    try t.Must(s.Len(), 0)        // stops the test
}
```

`t.Equal`, `t.Check`, `t.Failf` take no `try`; `t.Must`, `t.Require`,
`t.Fatalf` and `t.Skip` end the test and do. `t.Mem` is the test's own arena.
Tests run in parallel. See `examples/stack/`.

## When it does not compile

Read the whole message: most say what to write instead. `refused/` here holds
the forms people write first, each with the message shield gives for it. When
a form is unfamiliar, look it up in the reference rather than reaching for the
Go or Rust spelling.
