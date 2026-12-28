# Change files

`NNNN-slug.vlt`, one per change (DESIGN §1 of the BDD plan; id_vbdd's `change.vlt`):

```voltaic
import id_vbdd::change::{Change, adds, proposed}

pub change : Change
change = adds (proposed "0001-slug" "What changes" "Why") (&["area/rule/scenario"])
```

While a change is `proposed` or `accepted`, the scenarios it adds or modifies run expected-fail; once
`implemented` they must pass. build.rs compiles every file here and the suite (spec/suite.vlt) takes
them all: a change is a file, with no list to edit. `cargo test --test vbdd -- vbdd change new SLUG`
writes the next one.
