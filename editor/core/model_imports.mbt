// Names from the document model that core uses unqualified. A private
// `using`, so core's interface still names `@model`.

///|
using @model {
  type Emitter,
  type LineStyles,
  type SavedContext,
  type Selection,
  type StyleClasses,
  normalize_ranges,
  rebase_hist_selection,
  simple_selection,
}
