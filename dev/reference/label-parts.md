# Read a model-matrix column label as its components

A label such as `log(C):Gyes` joins components by `:`. Text from the
data (a factor level) enters a component only after a complete term: a
column name or a call. The label is therefore read from the left. Text
after a categorical column is compared with its levels and never
evaluated. A component is evaluated only when it is one plain call of
`.label_functions`, and nothing is evaluated after a component that
could not be read.

## Usage

``` r
.leading_call(text)

.parse_label(text)

.byte_text(text, from, to = nchar(text, "bytes"))

.first_component(label)

.label_parts(label, data = NULL, env = baseenv(), evaluate = TRUE)

.label_column_part(label, data)

.label_call_part(label, data, env)

.label_clash(label, hits, text, data)

.label_match(label, name, value, key)

.is_plain_call(text)

.label_column(label, data, env = baseenv())
```

## Arguments

- text, from, to:

  A string and byte positions in it: a level may hold bytes that are not
  valid text.

- label:

  A model-matrix column label.

- data:

  The stored data, or `NULL`: nothing is evaluated then.

- env:

  Where the functions of a call are looked up.

- evaluate:

  `FALSE` reads the label without evaluating any call: only columns of
  `data` are recognized, and every other component is judged by its
  text.

- hits:

  The levels that start the label, with their variable; `text` is the
  longest of them.

- name, value, key:

  The text, the values and the name of the term that starts the label.

## Value

A list of components, each a list with `text`; `vars`, the variables
behind it; `value`, its numeric column, or `NULL` when it is not
rebuilt; `factor`, the column or call whose level it names; `term`,
whether the text is a term with no level; `hits`, every level or suffix
that could end the component; and `clash`, whether the data allow more
than one reading.
