--  The key a list of names sorts by: case-insensitive and accent-folded, so
--  a name sorts the same however it is stored and next to its base letter,
--  instead of by raw UTF-8 byte -- where every non-ASCII name lands after all
--  of a .. z. Deterministic and self-contained: no locale or normalization
--  data is consulted, so the order never depends on the environment. Beside
--  Guikit.Unicode_Folding, which folds for a match rather than an order.
package Guikit.Sort_Keys is

   --  A case-insensitive, accent-folded sort key for Text. Every script's
   --  letters fold to lower case (Ada's own Unicode tables), and an accent or
   --  other combining mark is dropped, whether it is stored as a mark of its
   --  own (decomposed, as macOS and many SMB servers write names) or within a
   --  precomposed letter: the Latin, Greek and Cyrillic letters and the
   --  voiced kana fold to their base letter (a-with-umlaut becomes a, sharp-s
   --  becomes ss, Cyrillic short i becomes i, ga becomes ka), and decomposed
   --  Hangul jamo compose into their syllable. Bytes that are not UTF-8 are
   --  kept as they are.
   --
   --  @param Text Text to build a sort key for.
   --  @return Folded key; compare keys with String "<".
   function Fold_For_Sort (Text : String) return String;

end Guikit.Sort_Keys;
