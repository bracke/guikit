with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Guikit.Palette is
   --  Generic fuzzy search and ranking for a command-palette-style searchable list.
   --
   --  The caller builds a vector of Items -- each carrying an opaque Id plus the
   --  searchable/displayable strings -- and calls Search with the query text.
   --  Search returns the matching Items, scored and (for a non-empty query) ordered
   --  by relevance; an empty query returns every Item in its original order. The
   --  package is domain-free: it knows nothing about commands, localization, or any
   --  application model. The caller maps Item.Id back to its own domain object.

   --  Variable-length UTF-8 text retained by the control.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  One palette entry. Identifier, Label, Description and Shortcut are the
   --  searchable fields, matched with increasing base scores (an Identifier
   --  match ranks strongest, a Shortcut match weakest). Id is an opaque handle
   --  the caller uses to recover its own object; Enabled is carried through
   --  unchanged; Score is filled in by Search.
   --
   --  @field Id Opaque application handle.
   --  @field Identifier Highest-priority search field.
   --  @field Label Display caption.
   --  @field Description Secondary searchable text.
   --  @field Shortcut Searchable keyboard shortcut.
   --  @field Enabled Selectability flag supplied by the caller.
   --  @field Score Rank assigned by Search.
   type Item is record
      Id          : Natural := 0;
      Identifier  : UString;
      Label       : UString;
      Description : UString;
      Shortcut    : UString;
      Enabled     : Boolean := False;
      Score       : Natural := 0;
   end record;

   --  Searchable palette entries with their ranking information.
   package Item_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Item);

   --  How Search folds case before it compares: the caller's full Unicode
   --  case folding (an application with locale data supplies one), or null
   --  for the toolkit's own, which folds ASCII and Latin-1 letters only.
   --  The function must keep the text UTF-8.
   --
   --  @param Text UTF-8 text to fold for comparison.
   --  @return UTF-8 comparison key with case differences removed.
   type Fold_Function is access function (Text : String) return String;

   --  Filter and rank Items against a query.
   --
   --  Each returned Item's Score is its match: the sum over the query's tokens
   --  of each token's best field match, lower being better. A non-empty query
   --  drops Items that no token matches and orders the rest by Score, best
   --  first, and Items with equal Scores by their original position, so equally
   --  good matches keep their input order -- however many Items there are; an
   --  empty or all-whitespace query keeps every Item in its original order.
   --
   --  @param Query Search text; split into whitespace-separated tokens.
   --  @param Items Candidate entries in their natural (e.g. registry) order.
   --  @param Fold Case folding applied to the query and every field (null:
   --    the toolkit's ASCII and Latin-1 folding).
   --  @return Matching Items, scored, best-first for a non-empty query.
   function Search
     (Query : String;
      Items : Item_Vectors.Vector;
      Fold  : Fold_Function := null)
      return Item_Vectors.Vector;

end Guikit.Palette;
