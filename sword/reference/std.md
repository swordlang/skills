# The standard library, the parts used most

Sword 0.4.4. Every call below is made by a program in `../examples/` that
builds and runs. The full list of what a package exports is its source, under
`std/` in the Sword repository, and the [reference](https://swordlang.com/reference/).

A function that needs memory has a `mem.Allocator` parameter; nothing in the
library allocates without one.

## std/io

```sword
try io.Print("text\n")                   // a string, as is
try io.Println("a", 1, 2.5, true)        // any values, spaced, then a newline
try io.Printf("{} took {} ms\n", name, ms)
try io.Errorf("{}\n", why)               // the same, to stderr
```

`{}` formats any value, `{x}` in hex, `{.3}` with three decimals. None of
these needs an allocator.

## std/os

```sword
mut room := [8]string{}
args := os.Args(room[..])                // fills what it is given; args[0] is the program
home := os.EnvOr("HOME", "/tmp")
if level := os.Env("LOG_LEVEL") { ... }  // ?string: unset is not the same as empty
try os.Catch(os.Signal.Terminate)
sig := try os.WaitSignal()               // an ordinary wait, inside a task
n := os.Cpus()
```

## std/fs

```sword
try fs.WriteAll(path, []u8("hello\n"))
data := try fs.ReadAll(path, &arena)
try fs.Remove(path)
size := fs.Size(path) orelse 0           // ?u64: a missing file has no size
input := try fs.ReadStdin(&arena, 4096)  // takes room for 4096 bytes first
f := try fs.Open(path, mode)             // f.Read, f.Write, f.Close
```

`fs.Exists`, `fs.MakeDir`, `fs.RemoveDir`, `fs.Rename`, `fs.Stat`,
`fs.ReadDir(path, &arena)` and `fs.TempPath(prefix, buf[..])` are there too.

## std/strings

```sword
a == b                                   // compares the bytes; so does strings.Equal
strings.HasPrefix(s, "/api/")
strings.Contains(s, "x")
strings.TrimSpace(s)
n := try strings.ParseU64("42")
s := try strings.Concat(&arena, a, "/", b)
t := try strings.Join(&arena, parts, ", ")
```

`string(bytes)` and `[]u8(text)` convert between the two.

## std/mem

```sword
mut backing := [65536]u8{}
mut arena := mem.NewArena(backing[..])   // bumps through a buffer; Reset() starts over
xs := mem.Alloc[i64](&arena, n) orelse return error.OutOfMemory

mut sys := mem.NewSystem()               // the C heap
ys := mem.Alloc[u8](&sys, 4096) orelse return error.OutOfMemory
mem.Free(&sys, ys)
```

An arena per task or per request is the usual shape. Handing one arena to two
tasks is a compile error: an allocator is state that it changes.

## std/time

```sword
start := time.Now()                      // a clock that only counts forward
took := time.Since(start)                // a Duration
try io.Printf("{} ms\n", took.AsMillis())
time.Sleep(time.Millis(250))
stamp := time.Unix()                     // the wall clock, in seconds
```

A `Duration` is made with `time.Nanos`, `Micros`, `Millis` or `Seconds`, so a
function that takes one cannot be handed a bare number.

## std/json

```sword
doc := try json.Parse(data, &arena)
root := doc.Root()
name := doc.GetText(root, "name")
n := doc.GetNumber(root, "n", 0.0)       // with a fallback
if at := doc.Get(root, "items") { ... }  // ?u64, a position in the document

mut out := try bytes.New(&arena, 256)
mut w := json.NewWriter(&out)
w.BeginObject()
w.Key("name")
w.Str(name)
w.EndObject()
try w.Err()                              // the first error, if any write failed
```

## std/http

A server is a handler behind `Listen`; a handler is any struct with
`Serve(req *http.Request, mut res *http.Response) !void`, handed over as a
pointer.

```sword
mut server := try http.Listen(8080)
try server.Serve(&router)                // one task per connection

mut mux := http.NewMux()                 // routing by method and path
try mux.Get("/users/{id}", &users)       // req.Param("id")
try mux.Post("/users", &users)
try server.Serve(&mux)
```

In a handler: `req.Path`, `req.Query("q")`, `req.Param("id")`,
`req.Cookie("session")` (`?string`); `res.Text(200, "ok")`,
`res.JSON(200, body)`, `res.Printf(...)`, `res.SetHeader(name, value)`,
`res.Stream(200)` for a reply of unknown length. Writes to a response take no
`try`: the first failure is kept, and `res.Err()` reports it.

The client is `http.NewClient()`, with `Get`, `Post` and `Do` taking a host and
a port. The guide is https://swordlang.com/http/.

## std/testing

See the Tests section of `SKILL.md` and https://swordlang.com/testing/.
