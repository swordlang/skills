# Tasks, and what the race checker refuses

Sword 0.4.4. The guide this condenses is https://swordlang.com/concurrency/.
`../examples/tasks.sword` and `../examples/channels.sword` use every form
here.

## The shape

```sword
scope {
    for part in data.chunks(16) {
        spawn fill(part, 2)
    }
}
// every task has finished here
```

- `spawn` takes one function call, nothing else: no block, no closure. Its
  arguments are evaluated in the parent and copied into the task.
- `spawn` exists only inside a `scope`, and the closing brace waits for every
  task in it. Nothing can leave the scope early: no `return`, `break` or `try`
  that escapes the block. Do the fallible work before the scope.
- A task returns nothing. It writes its result into memory the parent gave
  it. A spawned function may return `!void`; when tasks fail, the scope
  fails with the error of the one spawned earliest, after all have finished.
- Nothing is cancelled: a failing task does not stop the others.
- `main` is itself a task, on a stack of `SWORD_STACK_KB` (a megabyte by
  default). A `main` that keeps a very large array in its frame needs that
  raised, or the array moved into an allocator.

## The rule

Within a scope, two uses of the same memory, under any name, are a compile
error unless both only read, or they are pieces of one `chunks` partition.
The parent's own uses inside the scope count too. A function parameter
without `mut` only reads; `mut` says the callee may write.

```sword
scope {
    spawn tally(data[0..32], &hits)     // both only read data: fine
    spawn tally(data[32..64], &hits)    // hits is atomic: fine
}

scope {
    spawn fill(data[0..32], 1)          // refused: fill writes, and a cut
    spawn fill(data[32..64], 2)         // made by hand is not a partition
}
```

Constant cuts of one slice handed to writing tasks are refused, and so are
cuts known only at run time (`xs[0..k]`, `xs[k..]`): the checker assumes they
overlap. `chunks` is the partition it accepts.

## Partitions

```sword
scope {
    for part in xs.chunks(n) {          // n elements a piece, the last shorter
        spawn work(part)                // one task per piece
    }
}
for off, part in xs.chunks(n) { ... }   // off is where the piece starts
```

One task per piece per turn: spawn directly in the `chunks` loop, with no
other loop of the scope around it or inside it, and not twice in one turn. A
spawn in each branch of an `if` is fine, since only one of them starts.

When the elements are themselves slices or pointers, two pieces can still
lead to the same memory: writing `rows[i][0]`, or handing `rows[i]` to a
`mut` parameter, from a task per piece is refused. Writing `rows[i]` itself is
fine.

## parallel for

```sword
parallel for i in 0..n {
    out[i] = f(in[i])                   // each turn writes only its own out[i]
}
parallel for i in 0..n reduce(+: sum) {
    sum += xs[i]
}
parallel for off, row in b.chunks(w) {  // a turn per piece
    row[j] = a[off + j]                 // no 'b' in the body, no reduce
}
```

A reduction gives the same answer on any number of threads, floats included.

## Memory one task shares with another

```sword
mut hits := atomic[u64](0)              // hits.Add(1), hits.Load(), hits.Store(v)
mut table := shared[Table](t)           // a mutex in front of a value
lock m := &table { ... }                // the only way in; the brace releases
lock read m := &table { ... }           // readers together, m is read-only
if lock m := &table { ... } else { ... }  // only if it is free
```

`atomic[T]` and `shared[T]` take no `mut`: the type already says the value
is written. A lock inside a lock on the same value is refused, and so is a
task started inside a `lock` block (it would outlive the lock): put the
`scope` inside the `lock`, or the `lock` inside the task. Two values locked in
opposite orders can deadlock and the compiler cannot see it; take locks in
one order. `shield test -sim` tries many interleavings and reports one that
deadlocks.

## The checker follows memory under every name

These are refused too:

- One `spawn` given the same memory twice, one of them to write:
  `spawn mix(buf[0..4], buf[..])`.
- A function whose tasks reach two of its parameters, one writing, called with
  the same memory for both: `two(&x, &x)`, `work(xs[..], xs[..])`.
- A slice stored by a call: after `put(&b, other[..])`, `b` reaches `other`,
  so a task on `b` beside one on `other` races.
- A slice held by a `shared` value: tasks that lock it take turns, but a task
  using the slice by its own name beside them races.
- A channel whose element carries a slice: whoever receives may write it, and
  two receivers of one such channel are refused even if one value is ever
  sent. Use one receiver, or a channel of numbers.
- A slice or pointer a function returns is the memory of the argument it was
  cut from: `h := head(xs, 4)` is `xs`. An allocation is new memory, two from
  one arena included.

## Channels

```sword
mut jobs := try chan[u64](&arena, 4)    // capacity 0 makes it a handover
try jobs <- v                           // waits while full; fails once closed
for job := <-jobs { ... }               // ?T: nil when closed and empty
close(jobs)
select {
case j := <-jobs: ...                   // j is ?T
case done <- 1: ...
default: ...                            // do not wait at all
}
```

A channel is a handle: it goes to a task by value and both copies are the
same channel.

## When a refusal is surprising

The message names the memory and points at the other use. The fix is almost
always one of: give each task its own piece with `chunks`, make the shared
thing `atomic[T]` or `shared[T]`, or move the use out of the scope.
